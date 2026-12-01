module EcologicalBayesianNetworksElicitationExt

using Dates: now
using BayesianNetworks: BayesianNetworks, AbstractBayesNet, BayesModel, DEFAULT_ATOL,
                        ModelCard, ParameterProvenance, bind_cpt, mechanism_names,
                        mechanism_of, mechanism_name, states, syntax, validate,
                        variable_names
using EcologicalBayesianNetworks: EcologicalBayesianNetworks, model_card
using ExpertElicitation: ExpertElicitation, CookeResult, ElicitationProtocolCard,
                         ElicitedCPT, ExpertAssessment, IDEAEstimate, IDEASummary,
                         QuantileJudgement, SeedQuestion, bind_elicited_cpt, cain_cpt,
                         check_bn_cpt_compatibility, cooke_classical_model,
                         fit_elicited_distribution, idea_aggregate, noisy_max_cpt,
                         noisy_or_cpt, pool_experts, ranked_node_cpt

function _build_cooke(spec_cooke)
    spec_cooke === nothing && return nothing
    spec_cooke isa CookeResult && return spec_cooke
    seeds = SeedQuestion[s isa SeedQuestion ? s :
                         SeedQuestion(s.name, s.realization;
                                      support_low=get(s, :support_low, -Inf),
                                      support_high=get(s, :support_high, Inf),
                                      scale=get(s, :scale, :uniform))
                         for s in spec_cooke.seed_questions]
    assessments = ExpertAssessment[a isa ExpertAssessment ? a :
                                   ExpertAssessment(a.expert, a.seed_quantiles;
                                                    probs=get(a, :probs,
                                                              [0.05, 0.50, 0.95]))
                                   for a in spec_cooke.expert_assessments]
    return cooke_classical_model(seeds, assessments)
end

function _to_idea_estimates(items, var::Symbol, round_num::Int)
    return IDEAEstimate[e isa IDEAEstimate ? e :
                        IDEAEstimate(e.low, e.high, e.best, e.confidence;
                                     expert=e.expert, round=round_num,
                                     lower=get(e, :lower, 0.0),
                                     upper=get(e, :upper, 1.0),
                                     variable=var)
                        for e in items]
end

function _pool_idea_prior(var::Symbol, var_states::Vector{Symbol}, spec,
                          cooke_res::Union{Nothing,CookeResult},
                          pooling::Symbol, explicit_weights)
    length(var_states) == 2 ||
        throw(ArgumentError("IDEA scalar prior specification for :$var requires a binary variable, got $(length(var_states)) states"))
    r1 = _to_idea_estimates(spec.round1, var, 1)
    r2 = haskey(spec, :round2) && spec.round2 !== nothing ?
         _to_idea_estimates(spec.round2, var, 2) : nothing
    summary = idea_aggregate(r1; round2=r2, target=get(spec, :target, 0.80),
                             scale=get(spec, :scale, :logit))
    final_rescaled = summary.round2 === nothing ? summary.round1 : summary.round2

    fitted = [fit_elicited_distribution(QuantileJudgement(est); family=:beta)
              for est in final_rescaled]
    exp_names = Symbol[est.expert for est in final_rescaled]

    w = if explicit_weights !== nothing
        Float64[Float64(x) for x in explicit_weights]
    elseif cooke_res !== nothing
        wmap = Dict(cooke_res.experts[i] => cooke_res.global_weights[i]
                    for i in eachindex(cooke_res.experts))
        raw = Float64[get(wmap, e, 0.0) for e in exp_names]
        sum(raw) > 0.0 ? (raw ./ sum(raw)) :
        fill(1.0 / length(exp_names), length(exp_names))
    else
        fill(1.0 / length(exp_names), length(exp_names))
    end

    pool = pool_experts(fitted, w; method=pooling, expert_names=exp_names)
    p_target = clamp(Float64(ExpertElicitation.Statistics.mean(pool)), 0.0, 1.0)
    target_state = Symbol(get(spec, :state, first(var_states)))
    idx = findfirst(==(target_state), var_states)
    idx === nothing &&
        throw(ArgumentError("target state :$target_state not in states $var_states of :$var"))
    probs = zeros(Float64, length(var_states))
    probs[idx] = p_target
    probs[3 - idx] = 1.0 - p_target
    return probs, summary, pool, exp_names
end

function _split_parent_spec(pspec, explicit_names=nothing)
    if !isempty(pspec) && first(pspec) isa Pair
        pnames = Symbol[Symbol(first(p)) for p in pspec]
        pstates = Vector{Symbol}[Symbol[Symbol(s) for s in last(p)] for p in pspec]
        return pnames, pstates
    end
    pstates = Vector{Symbol}[Symbol[Symbol(s) for s in ps] for ps in pspec]
    pnames = explicit_names === nothing ?
             Symbol[Symbol(:parent_, j) for j in eachindex(pstates)] :
             Symbol[Symbol(x) for x in explicit_names]
    return pnames, pstates
end

function _build_elicited_cpt(child::Symbol, spec)
    spec isa ElicitedCPT && return spec
    method = Symbol(get(spec, :method, :cain))
    if method === :cain
        return cain_cpt(spec.parent_states, spec.child_states, spec.anchor_best,
                        spec.anchor_worst, spec.single_steps; child_name=child)
    elseif method === :noisy_or
        inhib = haskey(spec, :inhibitor_probs) ? spec.inhibitor_probs :
                Float64[1.0 - Float64(p) for p in spec.cause_probs]
        pnames = haskey(spec, :parent_names) ? spec.parent_names :
                 get(spec, :cause_names, nothing)
        pstates = get(spec, :parent_states, nothing)
        if pstates !== nothing && !isempty(pstates) && first(pstates) isa Pair
            pnames, pstates = _split_parent_spec(pstates, pnames)
        end
        return noisy_or_cpt(inhib;
                            leak=get(spec, :leak, 0.0),
                            parent_names=pnames,
                            child_name=child,
                            child_states=get(spec, :child_states, [:absent, :present]),
                            parent_states=pstates)
    elseif method === :noisy_max
        p_cpts = haskey(spec, :parent_cpts) ? spec.parent_cpts : spec.cause_tables
        pnames = get(spec, :parent_names, nothing)
        pstates = get(spec, :parent_states, nothing)
        if pstates !== nothing && !isempty(pstates) && first(pstates) isa Pair
            pnames, pstates = _split_parent_spec(pstates, pnames)
        end
        leak_d = haskey(spec, :leak_dist) ? spec.leak_dist : get(spec, :leak, nothing)
        return noisy_max_cpt(p_cpts;
                             leak_dist=leak_d,
                             parent_names=pnames,
                             child_name=child,
                             parent_states=pstates,
                             child_states=get(spec, :child_states, nothing))
    elseif method === :ranked_node
        pnames, pstates = _split_parent_spec(spec.parent_states,
                                             get(spec, :parent_names, nothing))
        pn = Int[length(ps) for ps in pstates]
        cs = Symbol[Symbol(s) for s in spec.child_states]
        w = haskey(spec, :weights) && spec.weights !== nothing ? spec.weights :
            ones(Float64, length(pnames))
        return ranked_node_cpt(w, pn, length(cs);
                               function_type=get(spec, :function_type, :wmean),
                               variance=get(spec, :variance, 0.05),
                               w_min=get(spec, :w_min, 1.0),
                               w_max=get(spec, :w_max, 1.0),
                               parent_names=pnames,
                               child_name=child,
                               parent_states=pstates,
                               child_states=cs)
    end
    throw(ArgumentError("unsupported CPT elicitation method :$method for :$child"))
end

function _elicit_ecological_model(spec_or_bn;
                                  cpts::AbstractDict=Dict{Symbol,Any}(),
                                  priors::AbstractDict=Dict{Symbol,Any}(),
                                  cooke=nothing,
                                  idea=nothing,
                                  pooling::Symbol=:linear,
                                  weights=nothing,
                                  name::Symbol=:elicited_ecological_bn,
                                  decision_context::AbstractString="",
                                  endpoint::AbstractString="",
                                  spatial_extent::AbstractString="",
                                  temporal_extent::AbstractString="",
                                  citation::AbstractString="",
                                  license::AbstractString="",
                                  expert::AbstractString="",
                                  facilitator::AbstractString="")
    is_bench = !(spec_or_bn isa AbstractBayesNet) && hasproperty(spec_or_bn, :syntax)
    bn = is_bench ? spec_or_bn.syntax : spec_or_bn
    bn isa AbstractBayesNet ||
        throw(ArgumentError("expected a BayesNet or ecological_elicitation_benchmark NamedTuple, got $(typeof(spec_or_bn))"))

    # Resolve Cooke calibration model
    cooke_input = if cooke !== nothing
        cooke
    elseif is_bench && hasproperty(spec_or_bn, :seed_questions) &&
           hasproperty(spec_or_bn, :expert_assessments)
        (; seed_questions=spec_or_bn.seed_questions,
         expert_assessments=spec_or_bn.expert_assessments)
    else
        nothing
    end
    cooke_res = _build_cooke(cooke_input)

    # Resolve root priors (IDEA specifications, distributions/pools, or explicit vectors)
    eff_priors = Dict{Symbol,Any}()
    if is_bench && hasproperty(spec_or_bn, :idea_priors)
        for (k, v) in pairs(spec_or_bn.idea_priors)
            eff_priors[Symbol(k)] = v
        end
    end
    if idea !== nothing
        for (k, v) in pairs(idea)
            eff_priors[Symbol(k)] = v
        end
    end
    for (k, v) in pairs(priors)
        eff_priors[Symbol(k)] = v
    end

    # Resolve conditional CPTs
    eff_cpts = Dict{Symbol,Any}()
    if is_bench && hasproperty(spec_or_bn, :cain_cpts)
        for (k, v) in pairs(spec_or_bn.cain_cpts)
            eff_cpts[Symbol(k)] = v
        end
    end
    for (k, v) in pairs(cpts)
        eff_cpts[Symbol(k)] = v
    end

    eff_name = (name === :elicited_ecological_bn && is_bench &&
                hasproperty(spec_or_bn, :name)) ?
               Symbol(spec_or_bn.name, :_elicited) : name
    eff_ctx = (!isempty(decision_context) || !is_bench) ? String(decision_context) :
              String(get(spec_or_bn, :decision_context, ""))
    eff_ep = (!isempty(endpoint) || !is_bench) ? String(endpoint) :
             String(get(spec_or_bn, :endpoint, ""))
    eff_sp = (!isempty(spatial_extent) || !is_bench) ? String(spatial_extent) :
             String(get(spec_or_bn, :spatial_extent, ""))
    eff_tp = (!isempty(temporal_extent) || !is_bench) ? String(temporal_extent) :
             String(get(spec_or_bn, :temporal_extent, ""))
    eff_cit = (!isempty(citation) || !is_bench) ? String(citation) :
              String(get(spec_or_bn, :citation, ""))
    eff_lic = (!isempty(license) || !is_bench) ? String(license) :
              String(get(spec_or_bn, :license, ""))
    eff_sdefs = is_bench && hasproperty(spec_or_bn, :state_definitions) ?
                copy(spec_or_bn.state_definitions) :
                Dict{Symbol,String}(v => "" for v in variable_names(bn))

    m = BayesModel(bn;
                   extras=Dict{Symbol,Any}(:name => eff_name,
                                           :source => :ExpertElicitation,
                                           :pooling => pooling))
    idea_summaries = Dict{Symbol,IDEASummary}()
    pools = Dict{Symbol,Any}()
    elicited_cpts = Dict{Symbol,ElicitedCPT}()
    prov = Dict{Symbol,ParameterProvenance}()
    panel_set = Symbol[]
    ts = now()

    if cooke_res !== nothing
        append!(panel_set, cooke_res.experts)
    end

    # Bind root priors
    for (var, pspec) in pairs(eff_priors)
        vstates = collect(Symbol, states(bn, var))
        mech = mechanism_name(bn, mechanism_of(bn, var))
        if pspec isa AbstractVector{<:Real}
            m = bind_cpt(m, var => Float64[Float64(x) for x in pspec])
            prov[mech] = ParameterProvenance(; source_type=:elicited,
                                             citation=eff_cit,
                                             estimator="Direct expert prior elicitation",
                                             expert=String(expert),
                                             timestamp=ts)
        elseif pspec isa NamedTuple && haskey(pspec, :round1)
            probs, isum, pool, exps = _pool_idea_prior(var, vstates, pspec, cooke_res,
                                                       pooling, weights)
            idea_summaries[var] = isum
            pools[var] = pool
            for e in exps
                e in panel_set || push!(panel_set, e)
            end
            m = bind_cpt(m, var => probs)
            w_desc = cooke_res === nothing ? "equal weights" :
                     "Cooke performance weights (alpha*=$(round(cooke_res.alpha_star; digits=4)))"
            prov[mech] = ParameterProvenance(; source_type=:elicited,
                                             citation=eff_cit,
                                             estimator="IDEA 4-step + $(pooling) pooling with $(w_desc)",
                                             expert=isempty(expert) ? join(exps, ", ") :
                                                    String(expert),
                                             timestamp=ts,
                                             notes="Group IDEA best=$(round(isum.group_best; digits=3)), pooled mean=$(round(probs[1]; digits=3)).")
        else
            throw(ArgumentError("unsupported prior specification for :$var of type $(typeof(pspec))"))
        end
    end

    # Bind structured conditional CPTs
    for (var, cspec) in pairs(eff_cpts)
        ecpt = _build_elicited_cpt(var, cspec)
        elicited_cpts[var] = ecpt
        m = bind_elicited_cpt(m, ecpt)
        mech = mechanism_name(bn, mechanism_of(bn, var))
        prov[mech] = ParameterProvenance(; source_type=:elicited,
                                         citation=eff_cit,
                                         estimator="ExpertElicitation $(ecpt.method) structured CPT",
                                         expert=isempty(expert) ? join(panel_set, ", ") :
                                                String(expert),
                                         timestamp=ts,
                                         notes="Structured $(ecpt.method) CPT elicitation across parents $(ecpt.parent_names).")
    end

    validate(m; closed=true, unique_names=true, semantics=true)

    # Ensure every mechanism has provenance
    for mech in mechanism_names(bn)
        haskey(prov, mech) && continue
        prov[mech] = ParameterProvenance(; source_type=:elicited,
                                         citation=eff_cit,
                                         estimator="ExpertElicitation",
                                         expert=isempty(expert) ? join(panel_set, ", ") :
                                                String(expert),
                                         timestamp=ts)
    end

    isempty(panel_set) && push!(panel_set, isempty(expert) ? :panel : Symbol(expert))
    n_rounds = any(s -> s.round2 !== nothing, values(idea_summaries)) ? 2 : 1
    n_seeds = cooke_res === nothing ? 0 : length(cooke_res.seed_names)
    protocol_sym = if cooke_res !== nothing && !isempty(idea_summaries)
        :cooke_idea_cain
    elseif cooke_res !== nothing
        :cooke_classical
    elseif !isempty(idea_summaries)
        :idea
    else
        :structured_cpt
    end

    diag = Dict{Symbol,Any}(:pooling => pooling,
                            :n_elicited_cpts => length(elicited_cpts),
                            :n_idea_priors => length(idea_summaries))
    if cooke_res !== nothing
        diag[:cooke_alpha_star] = cooke_res.alpha_star
        diag[:cooke_dm_calibration] = cooke_res.dm_calibration
        diag[:cooke_dm_information_seed] = cooke_res.dm_information_seed
        diag[:cooke_dm_combined_score] = cooke_res.dm_combined_score
        diag[:cooke_global_weights] = Dict(cooke_res.experts[i] => cooke_res.global_weights[i]
                                           for i in eachindex(cooke_res.experts))
    end

    protocol_card = ElicitationProtocolCard(; protocol=protocol_sym,
                                            study_name=eff_name,
                                            target_variables=variable_names(bn),
                                            experts=panel_set,
                                            facilitator=String(facilitator),
                                            n_rounds=n_rounds,
                                            n_seed_questions=n_seeds,
                                            aggregation_method=pooling,
                                            notes=eff_ctx,
                                            diagnostics=diag)

    val_scores = Dict{Symbol,Float64}()
    if cooke_res !== nothing
        val_scores[:cooke_dm_calibration] = Float64(cooke_res.dm_calibration)
        val_scores[:cooke_dm_information] = Float64(cooke_res.dm_information_seed)
        val_scores[:cooke_dm_combined] = Float64(cooke_res.dm_combined_score)
    end

    proto_text = "Structured elicitation ($(protocol_sym), panel=$(join(panel_set, ", ")), rounds=$(n_rounds), seeds=$(n_seeds), pooling=$(pooling))."
    card = model_card(m;
                      name=eff_name,
                      decision_context=eff_ctx,
                      endpoint=eff_ep,
                      spatial_extent=eff_sp,
                      temporal_extent=eff_tp,
                      state_definitions=eff_sdefs,
                      provenance=prov,
                      elicitation_protocol=proto_text,
                      validation_summary=cooke_res === nothing ?
                                         "Structured expert elicitation without calibration seeds." :
                                         "Cooke Classical Model calibration=$(round(cooke_res.dm_calibration; digits=3)), information=$(round(cooke_res.dm_information_seed; digits=3)).",
                      validation_scores=val_scores,
                      intended_use="Expert-elicited ecological Bayesian network ready for empirical updating.",
                      license=eff_lic)

    return (; model=m, card=card, protocol_card=protocol_card, cooke=cooke_res,
            idea=idea_summaries, pools=pools, cpts=elicited_cpts)
end

function _elicit_cpt_model(m::BayesModel, ecpts;
                           card::Union{Nothing,ModelCard}=nothing,
                           expert::AbstractString="",
                           protocol::AbstractString="",
                           citation::AbstractString="",
                           notes::AbstractString="",
                           atol::Real=DEFAULT_ATOL,
                           renormalize::Bool=false)
    list = ecpts isa ElicitedCPT ? ElicitedCPT[ecpts] :
           ElicitedCPT[e for e in ecpts]
    isempty(list) && throw(ArgumentError("at least one ElicitedCPT must be provided"))

    updated = m
    bn = syntax(m)
    ts = now()
    prov = card === nothing ? Dict{Symbol,ParameterProvenance}() :
           copy(card.provenance)

    for ecpt in list
        chk = check_bn_cpt_compatibility(updated, ecpt)
        if !chk.compatible && !(renormalize && length(chk.issues) == 1 &&
                                occursin("normalisation", chk.issues[1]))
            throw(ArgumentError("ElicitedCPT for :$(ecpt.child_name) is incompatible with BayesModel: " *
                                join(chk.issues, "; ")))
        end
        updated = bind_elicited_cpt(updated, ecpt; atol=atol, renormalize=renormalize)
        mech = mechanism_name(bn, mechanism_of(bn, ecpt.child_name))
        prov[mech] = ParameterProvenance(; source_type=:elicited,
                                         citation=String(citation),
                                         estimator="ExpertElicitation $(ecpt.method) CPT",
                                         expert=String(expert),
                                         timestamp=ts,
                                         notes=String(notes))
    end

    updated_card = if card !== nothing
        ModelCard(updated;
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
                  elicitation_protocol=isempty(protocol) ? card.elicitation_protocol :
                                       String(protocol),
                  validation_summary=card.validation_summary,
                  validation_scores=copy(card.validation_scores),
                  intended_use=card.intended_use,
                  limitations=card.limitations,
                  license=card.license)
    else
        model_card(updated; provenance=prov, elicitation_protocol=String(protocol))
    end

    return (; model=updated, card=updated_card)
end

end # module EcologicalBayesianNetworksElicitationExt
