module EcologicalBayesianNetworksLearningExt

using Dates: now
using BayesianNetworkLearning: BayesianNetworkLearning, BNGraph, DiscreteBNFit, DiscreteCPT,
                               DiscreteDataset, StructureLearningResult, bn_score,
                               fit_bn_bayes, fit_bn_em, fit_bn_mle, learn_ges, learn_hc,
                               learn_pc, learn_tabu, update_bn_bayes
using BayesianNetworks: BayesianNetworks, AbstractBayesNet, BayesModel, ModelCard,
                        ParameterProvenance, bayesnet, bind_cpt, kernel, mechanism_names,
                        parents, states, syntax, validate, variable_name, variable_names
using BayesianNetworks: cpt as fk_cpt
using EcologicalBayesianNetworks: EcologicalBayesianNetworks, model_card

function _coerce_dataset(raw, states_dict::AbstractDict)
    raw isa DiscreteDataset && return raw, nothing
    if raw isa NamedTuple && haskey(raw, :data) && haskey(raw, :states)
        st = isempty(states_dict) ? raw.states : states_dict
        return DiscreteDataset(raw.data; states=st), raw
    end
    st = isempty(states_dict) ? nothing : states_dict
    return DiscreteDataset(raw; states=st), nothing
end

function _coerce_dag(dag, ds::DiscreteDataset)
    dag isa BNGraph && return dag
    dag isa StructureLearningResult && return dag.dag
    if dag isa BayesModel
        return _coerce_dag(syntax(dag), ds)
    elseif dag isa AbstractBayesNet
        nms = variable_names(dag)
        edges = Pair{Symbol,Symbol}[]
        for nm in nms
            for pid in parents(dag, nm)
                push!(edges, variable_name(dag, pid) => nm)
            end
        end
        return BNGraph(nms, edges)
    elseif dag isa AbstractVector{<:Pair}
        edges = Pair{Symbol,Symbol}[Symbol(first(e)) => Symbol(last(e)) for e in dag]
        return BNGraph(copy(ds.names), edges)
    end
    throw(ArgumentError("unsupported dag specification of type $(typeof(dag))"))
end

function _fit_to_bayes_model(fit::DiscreteBNFit; extras::AbstractDict=Dict{Symbol,Any}())
    vars = Pair{Symbol,Vector{Symbol}}[nm => copy(fit.cpts[nm].states)
                                       for nm in fit.dag.names]
    mechs = Pair{Symbol,Vector{Symbol}}[nm => copy(fit.cpts[nm].parents)
                                        for nm in fit.dag.names]
    bn = bayesnet(vars...; mechanisms=mechs, closed=true)
    meta = Dict{Symbol,Any}(:source => :BayesianNetworkLearning,
                            :method => fit.method,
                            :iss => fit.iss,
                            :n_obs => fit.n_obs,
                            :loglik => fit.loglik)
    for (k, v) in pairs(extras)
        meta[Symbol(k)] = v
    end
    m = BayesModel(bn; extras=meta)
    for nm in fit.dag.names
        m = bind_cpt(m, nm => fit.cpts[nm].probs)
    end
    validate(m; closed=true, unique_names=true, semantics=true)
    return m
end

function _bayes_model_to_prior_fit(m::BayesModel, iss::Float64)
    syn = syntax(m)
    nms = variable_names(syn)
    edges = Pair{Symbol,Symbol}[]
    for nm in nms
        for pid in parents(syn, nm)
            push!(edges, variable_name(syn, pid) => nm)
        end
    end
    dag = BNGraph(nms, edges)
    cpts = Dict{Symbol,DiscreteCPT}()
    for nm in nms
        k = kernel(m, nm)
        tbl = Array{Float64}(fk_cpt(k))
        pa_names = Symbol[variable_name(syn, pid) for pid in parents(syn, nm)]
        st = collect(Symbol, states(syn, nm))
        pstates = Vector{Symbol}[collect(Symbol, states(syn, p)) for p in pa_names]
        # Equivalent sample size `iss` per parent configuration row: Dirichlet alpha = iss * P(X | Pa)
        alpha = iss .* tbl
        zeros_cnt = zeros(Float64, size(tbl))
        cpts[nm] = DiscreteCPT(nm, pa_names, st, pstates, tbl, zeros_cnt,
                               zeros(Int, size(tbl)), alpha)
    end
    return DiscreteBNFit(dag, cpts, :bayes, iss, 0, 0.0, Float64[], Float64[], true,
                         Dict{Symbol,Any}(:prior_source => :BayesModel))
end

function _learn_ecological_model(data;
                                 dag=nothing,
                                 structure_method::Symbol=:hc,
                                 parameter_method::Symbol=:auto,
                                 score::Symbol=:bic,
                                 iss::Real=1.0,
                                 alpha::Real=0.05,
                                 states::AbstractDict=Dict{Symbol,Vector{Symbol}}(),
                                 name::Symbol=:learned_ecological_bn,
                                 decision_context::AbstractString="",
                                 endpoint::AbstractString="",
                                 dataset_name::AbstractString="",
                                 spatial_extent::AbstractString="",
                                 temporal_extent::AbstractString="",
                                 citation::AbstractString="",
                                 license::AbstractString="",
                                 notes::AbstractString="")
    ds, bench = _coerce_dataset(data, states)
    iss_f = Float64(iss)
    iss_f > 0.0 || throw(ArgumentError("iss must be strictly positive, got $iss"))

    struct_res = nothing
    learned_dag = if dag !== nothing
        _coerce_dag(dag, ds)
    elseif structure_method === :hc
        struct_res = learn_hc(ds; score=score, iss=iss_f)
        struct_res.dag
    elseif structure_method === :tabu
        struct_res = learn_tabu(ds; score=score, iss=iss_f)
        struct_res.dag
    elseif structure_method === :ges
        struct_res = learn_ges(ds; score=score, iss=iss_f)
        struct_res.dag
    elseif structure_method === :pc
        struct_res = learn_pc(ds; alpha=Float64(alpha))
        struct_res.dag
    else
        throw(ArgumentError("unsupported structure_method :$structure_method; expected :hc, :tabu, :ges, or :pc"))
    end

    pmethod = parameter_method === :auto ? (ds.has_missing ? :em : :bayes) :
              parameter_method
    fit = if pmethod === :bayes
        fit_bn_bayes(learned_dag, ds; iss=iss_f)
    elseif pmethod === :mle
        fit_bn_mle(learned_dag, ds)
    elseif pmethod === :em
        fit_bn_em(learned_dag, ds; iss=iss_f)
    else
        throw(ArgumentError("unsupported parameter_method :$parameter_method; expected :auto, :bayes, :mle, or :em"))
    end

    eff_name = (name === :learned_ecological_bn && bench !== nothing &&
                haskey(bench, :name)) ?
               Symbol(bench.name, :_learned) : name
    eff_ctx = (!isempty(decision_context) || bench === nothing) ? String(decision_context) :
              String(get(bench, :decision_context, ""))
    eff_ep = (!isempty(endpoint) || bench === nothing) ? String(endpoint) :
             String(get(bench, :endpoint, ""))
    eff_ds = (!isempty(dataset_name) || bench === nothing) ? String(dataset_name) :
             String(get(bench, :name, ""))
    eff_sp = (!isempty(spatial_extent) || bench === nothing) ? String(spatial_extent) :
             String(get(bench, :spatial_extent, ""))
    eff_tp = (!isempty(temporal_extent) || bench === nothing) ? String(temporal_extent) :
             String(get(bench, :temporal_extent, ""))
    eff_cit = (!isempty(citation) || bench === nothing) ? String(citation) :
              String(get(bench, :citation, ""))
    eff_lic = (!isempty(license) || bench === nothing) ? String(license) :
              String(get(bench, :license, ""))

    m = _fit_to_bayes_model(fit;
                            extras=Dict{Symbol,Any}(:name => eff_name,
                                                    :structure_method => (dag === nothing ?
                                                                          structure_method :
                                                                          :fixed_dag),
                                                    :parameter_method => pmethod))

    ts = now()
    est_desc = dag === nothing ?
               "BayesianNetworkLearning (structure=$(structure_method), score=$(score), parameters=$(pmethod), iss=$(iss_f), n=$(fit.n_obs))" :
               "BayesianNetworkLearning (fixed DAG, parameters=$(pmethod), iss=$(iss_f), n=$(fit.n_obs))"
    prov = Dict{Symbol,ParameterProvenance}()
    for mech in mechanism_names(syntax(m))
        prov[mech] = ParameterProvenance(; source_type=:empirical,
                                         citation=eff_cit,
                                         dataset=eff_ds,
                                         estimator=est_desc,
                                         timestamp=ts,
                                         notes=String(notes))
    end

    val_scores = Dict{Symbol,Float64}(:log_likelihood => Float64(fit.loglik),
                                      :n_observations => Float64(fit.n_obs))
    if !ds.has_missing
        val_scores[:bic] = Float64(bn_score(learned_dag, ds; score=:bic))
        val_scores[:bdeu] = Float64(bn_score(learned_dag, ds; score=:bdeu, iss=iss_f))
    end

    rationale = dag === nothing ?
                "Structure learned empirically from $(fit.n_obs) observations using $(structure_method) ($(score))." :
                "Expert/prespecified DAG structure fitted empirically to $(fit.n_obs) observations."

    card = model_card(m;
                      name=eff_name,
                      decision_context=eff_ctx,
                      endpoint=eff_ep,
                      spatial_extent=eff_sp,
                      temporal_extent=eff_tp,
                      graph_rationale=rationale,
                      provenance=prov,
                      validation_summary="Empirical training fit (n=$(fit.n_obs), log-likelihood=$(round(fit.loglik; digits=3))).",
                      validation_scores=val_scores,
                      intended_use="Empirically fitted ecological Bayesian network.",
                      license=eff_lic)

    return (; model=m, card=card, fit=fit, structure=struct_res)
end

function _update_ecological_model(m::BayesModel, data;
                                  iss::Real=10.0,
                                  card::Union{Nothing,ModelCard}=nothing,
                                  dataset_name::AbstractString="",
                                  citation::AbstractString="",
                                  notes::AbstractString="")
    iss_f = Float64(iss)
    iss_f > 0.0 || throw(ArgumentError("iss must be strictly positive, got $iss"))
    syn = syntax(m)
    st_dict = Dict{Symbol,Vector{Symbol}}(v => collect(Symbol, states(syn, v))
                                          for v in variable_names(syn))
    ds, bench = _coerce_dataset(data, st_dict)
    prior_fit = _bayes_model_to_prior_fit(m, iss_f)
    post_fit = update_bn_bayes(prior_fit, ds)

    eff_ds = (!isempty(dataset_name) || bench === nothing) ? String(dataset_name) :
             String(get(bench, :name, ""))
    eff_cit = (!isempty(citation) || bench === nothing) ? String(citation) :
              String(get(bench, :citation, ""))

    base_name = card === nothing ? Symbol(get(BayesianNetworks.extras(m), :name, :model)) :
                card.name
    updated_model = _fit_to_bayes_model(post_fit;
                                        extras=Dict{Symbol,Any}(:name => base_name,
                                                                :updated_with_n => post_fit.n_obs,
                                                                :prior_iss => iss_f))

    ts = now()
    est_desc = "Dirichlet-Multinomial conjugate update (prior_iss=$(iss_f), new_n=$(post_fit.n_obs))"
    prov = Dict{Symbol,ParameterProvenance}()
    for mech in mechanism_names(syntax(updated_model))
        old_p = card === nothing ? nothing : get(card.provenance, mech, nothing)
        old_note = (old_p !== nothing && !isempty(old_p.notes)) ?
                   "Prior: $(old_p.notes). " : ""
        prov[mech] = ParameterProvenance(; source_type=:empirical,
                                         citation=isempty(eff_cit) && old_p !== nothing ?
                                                  old_p.citation : eff_cit,
                                         dataset=eff_ds,
                                         estimator=est_desc,
                                         expert=old_p === nothing ? "" : old_p.expert,
                                         timestamp=ts,
                                         notes=strip(old_note * String(notes)))
    end

    val_scores = Dict{Symbol,Float64}(:log_likelihood => Float64(post_fit.loglik),
                                      :n_observations => Float64(post_fit.n_obs))
    if card !== nothing
        for (k, v) in pairs(card.validation_scores)
            haskey(val_scores, k) || (val_scores[k] = v)
        end
    end

    updated_card = if card !== nothing
        ModelCard(updated_model;
                  name=card.name,
                  model_version=card.model_version,
                  decision_context=card.decision_context,
                  endpoint=card.endpoint,
                  spatial_extent=card.spatial_extent,
                  temporal_extent=card.temporal_extent,
                  graph_rationale=card.graph_rationale,
                  alternative_structures=card.alternative_structures,
                  state_definitions=copy(card.state_definitions),
                  provenance=prov,
                  elicitation_protocol=card.elicitation_protocol,
                  validation_summary="Sequentially updated with $(post_fit.n_obs) empirical observations (prior ISS=$(iss_f)).",
                  validation_scores=val_scores,
                  intended_use=card.intended_use,
                  limitations=card.limitations,
                  license=card.license)
    else
        model_card(updated_model;
                   name=base_name,
                   provenance=prov,
                   validation_summary="Sequentially updated with $(post_fit.n_obs) empirical observations (prior ISS=$(iss_f)).",
                   validation_scores=val_scores)
    end

    return (; model=updated_model, card=updated_card, fit=post_fit)
end

end # module EcologicalBayesianNetworksLearningExt
