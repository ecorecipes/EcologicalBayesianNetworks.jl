# ModelCard helpers for built-in and zoo models, deterministic ecological benchmark
# datasets and elicitation scenarios, and zero-overwrite weak-dependency extension stubs
# for `BayesianNetworkLearning` and `ExpertElicitation`.

# ==============================================================================
# 1. Populated ModelCard builders for zoo and built-in models
# ==============================================================================

const _BUILTIN_CARD_METADATA = Dict{String,NamedTuple}("reference_habitat_bn" => (decision_context="Evaluating how climate, irrigation, and grazing pressure propagate through soil moisture and vegetation to habitat quality and species occupancy (SPEC §45).",
                                                                                  endpoint="Occupancy",
                                                                                  spatial_extent="Landscape patch scale (synthetic reference ecological network)",
                                                                                  temporal_extent="Single seasonal snapshot",
                                                                                  graph_rationale="Causal hierarchy from abiotic drivers (Climate, Irrigation) and disturbance (GrazingPressure) through SoilMoisture and Vegetation to HabitatQuality and Occupancy.",
                                                                                  state_definitions=Dict{Symbol,
                                                                                                         String}(:Climate => "Regional seasonal precipitation regime (dry, normal, wet).",
                                                                                                                 :Irrigation => "Applied supplementary water level (low, high).",
                                                                                                                 :SoilMoisture => "Root-zone moisture availability (low, medium, high).",
                                                                                                                 :GrazingPressure => "Herbivore grazing intensity (low, high).",
                                                                                                                 :Vegetation => "Standing vegetation cover class (sparse, moderate, dense).",
                                                                                                                 :HabitatQuality => "Composite structural habitat suitability (poor, good).",
                                                                                                                 :Occupancy => "Focal species presence at the patch (absent, present)."),
                                                                                  elicitation_protocol="Reference specification tables (SPEC §45) aligned with BayesianNetworkFormats habitat_reference fixtures.",
                                                                                  intended_use="Ecosystem reference benchmark, causal-query testing, and pedagogical workflows.",
                                                                                  limitations="Synthetic parameterisation; not calibrated to a specific field site without local updating.",
                                                                                  source_type=:literature,
                                                                                  estimator="SPEC §45 reference CPT specification"),
                                                       "reference_grazing_id" => (decision_context="Selecting grazing management intensity (exclude, reduce, maintain) given climate forecasts and current vegetation to maximise expected conservation benefit less management cost (SPEC §46).",
                                                                                  endpoint="Biodiversity",
                                                                                  spatial_extent="Managed pastoral paddock / reserve scale (synthetic reference influence diagram)",
                                                                                  temporal_extent="Single management season",
                                                                                  graph_rationale="Separates the management decision (GrazingManagement) from realised disturbance (GrazingPressure) to model uncertain implementation (SPEC §42), with additive utilities ConservationBenefit and ManagementCost.",
                                                                                  state_definitions=Dict{Symbol,
                                                                                                         String}(:Climate => "Realised seasonal climate (dry, normal, wet).",
                                                                                                                 :ClimateForecast => "Pre-season meteorological forecast (dry, normal, wet).",
                                                                                                                 :SoilMoisture => "Root-zone moisture availability (low, medium, high).",
                                                                                                                 :CurrentVegetation => "Observed pre-season vegetation cover (sparse, moderate, dense).",
                                                                                                                 :GrazingManagement => "Management action (exclude, reduce, maintain).",
                                                                                                                 :GrazingPressure => "Realised grazing pressure after implementation (low, high).",
                                                                                                                 :Vegetation => "Post-season vegetation cover (sparse, moderate, dense).",
                                                                                                                 :HabitatQuality => "Structural habitat suitability (poor, good).",
                                                                                                                 :Occupancy => "Focal species occupancy (absent, present).",
                                                                                                                 :Biodiversity => "Overall site biodiversity state (low, high)."),
                                                                                  elicitation_protocol="Reference specification tables (SPEC §46) aligned with BayesianNetworkFormats grazing_reference_id fixtures.",
                                                                                  intended_use="Reference benchmark for influence-diagram optimisation and value-of-information workflows.",
                                                                                  limitations="Synthetic reference utilities (ConservationBenefit = 0/100; ManagementCost = -40/-15/0).",
                                                                                  source_type=:literature,
                                                                                  estimator="SPEC §46 reference CPT and utility specification"))

function _infer_endpoint(bn)
    vars = BayesianNetworks.variable_names(bn)
    isempty(vars) && return ""
    sinks = Symbol[v for v in vars if isempty(BayesianNetworks.children(bn, v))]
    return isempty(sinks) ? String(last(vars)) : String(last(sinks))
end

"""
    model_card(name; kwargs...) -> ModelCard
    model_card(m::BayesModel; spec = nothing, kwargs...) -> ModelCard
    model_card(m::InfluenceDiagramModel; spec = nothing, kwargs...) -> ModelCard

Construct a populated `BayesianNetworks.ModelCard` with per-mechanism
`ParameterProvenance` for a registered zoo model (including the built-in
`"reference_habitat_bn"` and `"reference_grazing_id"` models) or an existing `BayesModel` /
`InfluenceDiagramModel`.

For built-in and published zoo models, populates narrative context, state definitions,
licence, citation metadata, and provenance entries for every mechanism so that
`BayesianNetworks.undocumented_mechanisms(card)` is empty. Any `ModelCard` field may be
overridden via keyword arguments.
"""
function model_card(m::BayesModel; spec::Union{Nothing,ModelSpec}=nothing, kw...)
    bn = BayesianNetworks.syntax(m)
    spec_meta = spec === nothing ? nothing : get(_BUILTIN_CARD_METADATA, spec.name, nothing)
    default_name = spec === nothing ?
                   Symbol(get(BayesianNetworks.extras(m), :name, :model)) :
                   Symbol(spec.name)
    default_ctx = if spec_meta !== nothing
        spec_meta.decision_context
    elseif spec !== nothing
        "$(spec.title) (category: $(spec.category))."
    else
        ""
    end
    default_ep = spec_meta !== nothing ? spec_meta.endpoint : _infer_endpoint(bn)
    default_license = spec === nothing ? "" : spec.licence
    default_rationale = if spec_meta !== nothing
        spec_meta.graph_rationale
    elseif spec !== nothing
        isempty(spec.notes) ? spec.title : spec.notes
    else
        ""
    end
    default_sdefs = if spec_meta !== nothing
        copy(spec_meta.state_definitions)
    else
        Dict{Symbol,String}(v => "" for v in BayesianNetworks.variable_names(bn))
    end
    default_spatial = spec_meta !== nothing ? spec_meta.spatial_extent : ""
    default_temporal = spec_meta !== nothing ? spec_meta.temporal_extent : ""
    default_elicit = spec_meta !== nothing ? spec_meta.elicitation_protocol : ""
    default_use = spec_meta !== nothing ? spec_meta.intended_use :
                  (spec === nothing ? "" :
                   "Published ecological model from the zoo ($(spec.category)).")
    default_lim = spec_meta !== nothing ? spec_meta.limitations : ""

    prov = Dict{Symbol,ParameterProvenance}()
    if spec !== nothing
        src_type = spec_meta !== nothing ? spec_meta.source_type : :literature
        est = spec_meta !== nothing ? spec_meta.estimator :
              "Published $(spec.format) CPT specification"
        cit = isempty(spec.doi) ? spec.citation : "$(spec.citation) (DOI: $(spec.doi))"
        for mech in BayesianNetworks.mechanism_names(bn)
            prov[mech] = ParameterProvenance(; source_type=src_type, citation=cit,
                                             dataset=spec.name, estimator=est,
                                             notes=spec.notes)
        end
    end

    defaults = (name=default_name, decision_context=default_ctx, endpoint=default_ep,
                spatial_extent=default_spatial, temporal_extent=default_temporal,
                graph_rationale=default_rationale, state_definitions=default_sdefs,
                provenance=prov, elicitation_protocol=default_elicit,
                intended_use=default_use, limitations=default_lim,
                license=default_license)
    return ModelCard(m; merge(defaults, NamedTuple(kw))...)
end

function model_card(m::InfluenceDiagramModel; spec::Union{Nothing,ModelSpec}=nothing, kw...)
    bm = InfluenceDiagrams.bayes_model(m)
    id = InfluenceDiagrams.syntax(m)
    d_names = InfluenceDiagrams.decision_names(id)
    u_names = InfluenceDiagrams.utility_names(id)
    base_card = model_card(bm; spec=spec, kw...)
    if isempty(base_card.decision_context) && !isempty(d_names)
        ctx = "Influence diagram with decision(s) $(join(d_names, ", ")) and utility node(s) $(join(u_names, ", "))."
        return ModelCard(bm;
                         name=base_card.name, model_version=base_card.model_version,
                         decision_context=ctx, endpoint=base_card.endpoint,
                         spatial_extent=base_card.spatial_extent,
                         temporal_extent=base_card.temporal_extent,
                         graph_rationale=base_card.graph_rationale,
                         alternative_structures=base_card.alternative_structures,
                         state_definitions=base_card.state_definitions,
                         provenance=base_card.provenance,
                         elicitation_protocol=base_card.elicitation_protocol,
                         validation_summary=base_card.validation_summary,
                         validation_scores=base_card.validation_scores,
                         intended_use=base_card.intended_use,
                         limitations=base_card.limitations, license=base_card.license)
    end
    return base_card
end

function model_card(name::Union{AbstractString,Symbol,ModelSpec}; kw...)
    spec = model_info(name)
    m = load_model(spec)
    return model_card(m; spec=spec, kw...)
end

# ==============================================================================
# 2. Ecological Benchmark Datasets & Elicitation Scenarios
# ==============================================================================

function _samples_to_column_table(samples::Vector{Dict{Symbol,Symbol}},
                                  vars::Vector{Symbol})
    cols = Tuple(Symbol[s[v] for s in samples] for v in vars)
    return NamedTuple{Tuple(vars)}(cols)
end

"""
    ecological_benchmark_dataset(name::Symbol = :habitat; n::Integer = 400, seed::Integer = 42)
        -> NamedTuple

Generate a deterministic, Tables.jl-compatible ecological tabular benchmark dataset for
structure and parameter learning workflows (ready to pass to
[`learn_ecological_model`](@ref) or `BayesianNetworkLearning.DiscreteDataset`).

Available benchmarks:
- `:habitat`: `n` ancestral samples drawn from `reference_habitat_model`
  (7 variables, 6 causal arcs, endpoint `:Occupancy`);
- `:riparian_health`: `n` samples from a 4-variable freshwater riparian network
  (`Flow -> WaterQuality`, `RiparianBuffer -> WaterQuality`, `WaterQuality -> FishPersistence`,
  `Flow -> FishPersistence`);
- `:estuary_bloom`: `n` samples from a 3-variable coastal eutrophication chain
  (`Rainfall -> NutrientRunoff -> AlgalBloom`).

Returns a named tuple `(; name, data, states, truth_model, truth_edges, endpoint,
decision_context, spatial_extent, temporal_extent, citation, license)` where `data` is a
column `NamedTuple` of `Vector{Symbol}`.
"""
function ecological_benchmark_dataset(name::Symbol=:habitat; n::Integer=400,
                                      seed::Integer=42)
    ni = Int(n)
    ni >= 1 || throw(ArgumentError("n must be at least 1, got $n"))
    rng = MersenneTwister(seed)

    if name === :habitat
        m = reference_habitat_model()
        bn = BayesianNetworks.syntax(m)
        vars = BayesianNetworks.variable_names(bn)
        samples = BayesianNetworks.sample(m, ni; rng=rng)
        data = _samples_to_column_table(samples, vars)
        st = Dict{Symbol,Vector{Symbol}}(v => BayesianNetworks.states(bn, v) for v in vars)
        edges = Pair{Symbol,Symbol}[]
        for v in vars
            for p in BayesianNetworks.parents(bn, v)
                push!(edges, BayesianNetworks.variable_name(bn, p) => v)
            end
        end
        return (name=:habitat, data=data, states=st, truth_model=m, truth_edges=edges,
                endpoint="Occupancy",
                decision_context="Habitat suitability and occupancy learning benchmark (SPEC §45).",
                spatial_extent="Landscape patch scale (synthetic)",
                temporal_extent="Single season",
                citation="ecorecipes SPEC §45 synthetic ecological benchmark",
                license="CC0 1.0")
    elseif name === :riparian_health
        bn = BayesianNetworks.bayesnet(:Flow => [:low, :high],
                                       :RiparianBuffer => [:degraded, :intact],
                                       :WaterQuality => [:poor, :moderate, :good],
                                       :FishPersistence => [:declines, :persists];
                                       mechanisms=[:WaterQuality => (:Flow, :RiparianBuffer),
                                                   :FishPersistence => (:WaterQuality,
                                                                        :Flow)])
        wq = zeros(2, 2, 3)
        wq[1, 1, :] = [0.75, 0.20, 0.05]
        wq[1, 2, :] = [0.30, 0.45, 0.25]
        wq[2, 1, :] = [0.35, 0.40, 0.25]
        wq[2, 2, :] = [0.05, 0.20, 0.75]
        fp = zeros(3, 2, 2)
        fp[1, 1, :] = [0.90, 0.10]
        fp[1, 2, :] = [0.70, 0.30]
        fp[2, 1, :] = [0.55, 0.45]
        fp[2, 2, :] = [0.30, 0.70]
        fp[3, 1, :] = [0.20, 0.80]
        fp[3, 2, :] = [0.05, 0.95]
        m = BayesianNetworks.bind_cpt(BayesModel(bn),
                                      [:Flow => [0.45, 0.55],
                                       :RiparianBuffer => [0.40, 0.60],
                                       :WaterQuality => wq,
                                       :FishPersistence => fp])
        vars = BayesianNetworks.variable_names(bn)
        samples = BayesianNetworks.sample(m, ni; rng=rng)
        data = _samples_to_column_table(samples, vars)
        st = Dict{Symbol,Vector{Symbol}}(v => BayesianNetworks.states(bn, v) for v in vars)
        edges = [:Flow => :WaterQuality, :RiparianBuffer => :WaterQuality,
                 :WaterQuality => :FishPersistence, :Flow => :FishPersistence]
        return (name=:riparian_health, data=data, states=st, truth_model=m,
                truth_edges=edges, endpoint="FishPersistence",
                decision_context="Freshwater riparian buffer and environmental flow assessment.",
                spatial_extent="Catchment reach scale (synthetic)",
                temporal_extent="Annual monitoring cycle",
                citation="ecorecipes riparian restoration benchmark",
                license="CC0 1.0")
    elseif name === :estuary_bloom
        bn = BayesianNetworks.bayesnet(:Rainfall => [:dry, :wet],
                                       :NutrientRunoff => [:low, :high],
                                       :AlgalBloom => [:clear, :bloom];
                                       mechanisms=[:NutrientRunoff => :Rainfall,
                                                   :AlgalBloom => :NutrientRunoff])
        m = BayesianNetworks.bind_cpt(BayesModel(bn),
                                      [:Rainfall => [0.55, 0.45],
                                       :NutrientRunoff => [0.85 0.15; 0.15 0.85],
                                       :AlgalBloom => [0.90 0.10; 0.20 0.80]])
        vars = BayesianNetworks.variable_names(bn)
        samples = BayesianNetworks.sample(m, ni; rng=rng)
        data = _samples_to_column_table(samples, vars)
        st = Dict{Symbol,Vector{Symbol}}(v => BayesianNetworks.states(bn, v) for v in vars)
        edges = [:Rainfall => :NutrientRunoff, :NutrientRunoff => :AlgalBloom]
        return (name=:estuary_bloom, data=data, states=st, truth_model=m,
                truth_edges=edges, endpoint="AlgalBloom",
                decision_context="Estuarine eutrophication early-warning screening.",
                spatial_extent="Estuary basin (synthetic)",
                temporal_extent="Summer bloom window",
                citation="ecorecipes estuarine eutrophication benchmark",
                license="CC0 1.0")
    end
    throw(ArgumentError("unknown ecological benchmark dataset :$name; available: :habitat, :riparian_health, :estuary_bloom"))
end

"""
    ecological_elicitation_benchmark(name::Symbol = :riparian_restoration) -> NamedTuple

Return a self-contained structured ecological expert-elicitation benchmark scenario
containing:

- `syntax::BayesNet`: causal network (`Flow -> HabitatCondition`,
  `Riparian -> HabitatCondition`, `HabitatCondition -> FishPersistence`);
- `seed_questions` and `expert_assessments`: 8 calibration seed questions and 3 synthetic
  ecologists (well-calibrated, moderate, and overconfident) for Cooke's Classical Model;
- `idea_priors`: Round-1 and Round-2 four-step IDEA interval judgements for the root
  ecological drivers (`:Flow` and `:Riparian`);
- `cain_cpts`: Cain (2001) anchor-and-interpolation specifications for conditional nodes
  (`:HabitatCondition` and `:FishPersistence`);
- ecological `ModelCard` narrative metadata (`decision_context`, `endpoint`,
  `state_definitions`, `spatial_extent`, `temporal_extent`, `license`).

Pass directly to [`elicit_ecological_model`](@ref) once `using ExpertElicitation` is loaded.
"""
function ecological_elicitation_benchmark(name::Symbol=:riparian_restoration)
    name === :riparian_restoration ||
        throw(ArgumentError("unknown elicitation benchmark :$name; available: :riparian_restoration"))
    bn = BayesianNetworks.bayesnet(:Flow => [:high, :low],
                                   :Riparian => [:intact, :degraded],
                                   :HabitatCondition => [:good, :moderate, :poor],
                                   :FishPersistence => [:persists, :declines];
                                   mechanisms=[:HabitatCondition => (:Flow, :Riparian),
                                               :FishPersistence => :HabitatCondition])

    # 8 ecological calibration seed questions with known empirical realizations.
    seed_questions = [(name=:baseflow_index, realization=0.42, support_low=0.0,
                       support_high=1.0),
                      (name=:canopy_shade_pct, realization=64.0, support_low=0.0,
                       support_high=100.0),
                      (name=:juvenile_survival, realization=0.28, support_low=0.0,
                       support_high=1.0),
                      (name=:dissolved_oxygen, realization=7.8, support_low=0.0,
                       support_high=15.0),
                      (name=:riffle_fraction, realization=0.35, support_low=0.0,
                       support_high=1.0),
                      (name=:macroinvertebrate_richness, realization=18.0, support_low=0.0,
                       support_high=50.0),
                      (name=:sediment_fines_pct, realization=22.0, support_low=0.0,
                       support_high=100.0),
                      (name=:summer_temp_c, realization=19.5, support_low=0.0,
                       support_high=35.0)]

    # Expert quantile matrices at probs = [0.05, 0.50, 0.95].
    # ecologist_a: well calibrated and informative;
    # ecologist_b: calibrated but wider intervals;
    # ecologist_c: overconfident (narrow intervals missing several realizations).
    expert_assessments = [(expert=:ecologist_a,
                           probs=[0.05, 0.50, 0.95],
                           seed_quantiles=[0.30 0.44 0.58;
                                           50.0 62.0 74.0;
                                           0.18 0.27 0.38;
                                           6.5 7.9 9.2;
                                           0.24 0.34 0.46;
                                           13.0 17.5 23.0;
                                           14.0 23.0 34.0;
                                           17.0 19.2 21.8]),
                          (expert=:ecologist_b,
                           probs=[0.05, 0.50, 0.95],
                           seed_quantiles=[0.15 0.48 0.80;
                                           30.0 60.0 88.0;
                                           0.10 0.35 0.70;
                                           4.0 8.2 12.0;
                                           0.10 0.40 0.75;
                                           8.0 20.0 36.0;
                                           5.0 25.0 60.0;
                                           12.0 20.0 28.0]),
                          (expert=:ecologist_c,
                           probs=[0.05, 0.50, 0.95],
                           seed_quantiles=[0.50 0.56 0.62;
                                           72.0 78.0 84.0;
                                           0.40 0.46 0.52;
                                           9.0 9.6 10.2;
                                           0.48 0.54 0.60;
                                           25.0 28.0 31.0;
                                           38.0 43.0 48.0;
                                           22.5 24.0 25.5])]

    # IDEA 4-step estimates for probability of the first state of each root node:
    # P(Flow = high) and P(Riparian = intact).
    idea_priors = Dict{Symbol,NamedTuple}(:Flow => (state=:high,
                                                    round1=[(expert=:ecologist_a, low=0.42,
                                                             best=0.58, high=0.74,
                                                             confidence=0.80),
                                                            (expert=:ecologist_b, low=0.30,
                                                             best=0.52, high=0.76,
                                                             confidence=0.80),
                                                            (expert=:ecologist_c, low=0.65,
                                                             best=0.75, high=0.83,
                                                             confidence=0.85)],
                                                    round2=[(expert=:ecologist_a, low=0.44,
                                                             best=0.57, high=0.70,
                                                             confidence=0.80),
                                                            (expert=:ecologist_b, low=0.38,
                                                             best=0.55, high=0.72,
                                                             confidence=0.80),
                                                            (expert=:ecologist_c, low=0.50,
                                                             best=0.62, high=0.74,
                                                             confidence=0.80)]),
                                          :Riparian => (state=:intact,
                                                        round1=[(expert=:ecologist_a,
                                                                 low=0.32, best=0.46,
                                                                 high=0.62,
                                                                 confidence=0.80),
                                                                (expert=:ecologist_b,
                                                                 low=0.25, best=0.45,
                                                                 high=0.68,
                                                                 confidence=0.80),
                                                                (expert=:ecologist_c,
                                                                 low=0.55, best=0.65,
                                                                 high=0.74,
                                                                 confidence=0.85)],
                                                        round2=[(expert=:ecologist_a,
                                                                 low=0.35, best=0.47,
                                                                 high=0.60,
                                                                 confidence=0.80),
                                                                (expert=:ecologist_b,
                                                                 low=0.30, best=0.46,
                                                                 high=0.62,
                                                                 confidence=0.80),
                                                                (expert=:ecologist_c,
                                                                 low=0.40, best=0.52,
                                                                 high=0.64,
                                                                 confidence=0.80)]))

    # Cain (2001) anchor-and-interpolation specifications for conditional nodes.
    cain_cpts = Dict{Symbol,NamedTuple}(:HabitatCondition => (parent_states=[:Flow => [:high,
                                                                                       :low],
                                                                             :Riparian => [:intact,
                                                                                           :degraded]],
                                                              child_states=[:good,
                                                                            :moderate,
                                                                            :poor],
                                                              anchor_best=[0.80, 0.15,
                                                                           0.05],
                                                              anchor_worst=[0.05, 0.25,
                                                                            0.70],
                                                              single_steps=[[0.35, 0.40,
                                                                             0.25],
                                                                            [0.40, 0.40,
                                                                             0.20]]),
                                        :FishPersistence => (parent_states=[:HabitatCondition => [:good,
                                                                                                  :moderate,
                                                                                                  :poor]],
                                                             child_states=[:persists,
                                                                           :declines],
                                                             anchor_best=[0.90, 0.10],
                                                             anchor_worst=[0.15, 0.85],
                                                             single_steps=[[[0.55, 0.45],
                                                                            [0.15, 0.85]]]))

    return (name=:riparian_restoration,
            syntax=bn,
            seed_questions=seed_questions,
            expert_assessments=expert_assessments,
            idea_priors=idea_priors,
            cain_cpts=cain_cpts,
            decision_context="Prioritising riparian restoration and environmental flow releases for native fish persistence.",
            endpoint="FishPersistence",
            spatial_extent="Temperate lowland catchment (synthetic elicitation benchmark)",
            temporal_extent="5-year management horizon",
            state_definitions=Dict{Symbol,String}(:Flow => "Seasonal environmental flow regime (high, low).",
                                                  :Riparian => "Riparian vegetation buffer condition (intact, degraded).",
                                                  :HabitatCondition => "Instream physical habitat quality (good, moderate, poor).",
                                                  :FishPersistence => "Native fish population persistence (persists, declines)."),
            citation="ecorecipes structured ecological elicitation benchmark (Cooke 1991; Cain 2001; Hemming et al. 2018)",
            license="CC0 1.0")
end

# ==============================================================================
# 3. Zero-overwrite weak-dependency extension stubs (`Base.get_extension`)
# ==============================================================================

"""
    learn_ecological_model(data; dag = nothing, structure_method = :hc,
                           parameter_method = :auto, score = :bic, iss = 1.0,
                           alpha = 0.05, states = Dict{Symbol,Vector{Symbol}}(),
                           name = :learned_ecological_bn, decision_context = "",
                           endpoint = "", dataset_name = "", spatial_extent = "",
                           temporal_extent = "", citation = "", license = "",
                           notes = "") -> NamedTuple{(:model, :card, :fit, :structure)}

Learn an ecological Bayesian network (both structure and parameters, or parameters on a
supplied `dag`) from tabular ecological data (a `Tables.jl` column table, an
[`ecological_benchmark_dataset`](@ref) named tuple, or a
`BayesianNetworkLearning.DiscreteDataset`) and return a validated
`BayesianNetworks.BayesModel` paired with a fully populated `ModelCard` and per-mechanism
`:empirical` `ParameterProvenance`.

Requires `using BayesianNetworkLearning` (activates weak-dependency extension
`EcologicalBayesianNetworksLearningExt`). Throws [`MissingZooExtensionError`](@ref) if
`BayesianNetworkLearning` is not loaded.
"""
function learn_ecological_model(args...; kwargs...)
    ext = Base.get_extension(EcologicalBayesianNetworks,
                             :EcologicalBayesianNetworksLearningExt)
    ext === nothing &&
        throw(MissingZooExtensionError(:learn_ecological_model, :BayesianNetworkLearning))
    return ext._learn_ecological_model(args...; kwargs...)
end

"""
    update_ecological_model(model::BayesModel, data; iss = 10.0, card = nothing,
                            dataset_name = "", citation = "", notes = "")
        -> NamedTuple{(:model, :card, :fit)}

Perform exact conjugate Dirichlet–Multinomial Bayesian updating of an existing ecological
`BayesModel` (e.g. an expert-elicited model or `reference_habitat_model`) with new
tabular ecological observations `data`, using `iss` as the prior equivalent sample size per
CPT row and returning the updated `BayesModel` alongside an updated `ModelCard` carrying
per-mechanism `:empirical` `ParameterProvenance`.

Requires `using BayesianNetworkLearning` (activates weak-dependency extension
`EcologicalBayesianNetworksLearningExt`). Throws [`MissingZooExtensionError`](@ref) if
`BayesianNetworkLearning` is not loaded.
"""
function update_ecological_model(args...; kwargs...)
    ext = Base.get_extension(EcologicalBayesianNetworks,
                             :EcologicalBayesianNetworksLearningExt)
    ext === nothing &&
        throw(MissingZooExtensionError(:update_ecological_model, :BayesianNetworkLearning))
    return ext._update_ecological_model(args...; kwargs...)
end

"""
    elicit_ecological_model(spec_or_bn; cpts = Dict(), priors = Dict(), cooke = nothing,
                            idea = nothing, pooling = :linear, weights = nothing,
                            name = :elicited_ecological_bn, decision_context = "",
                            endpoint = "", spatial_extent = "", temporal_extent = "",
                            citation = "", license = "", expert = "",
                            facilitator = "") -> NamedTuple

Construct a calibrated ecological `BayesianNetworks.BayesModel` directly from structured
expert elicitation (Cooke's Classical Model calibration weights, four-step IDEA protocol,
opinion pooling, and Cain / Noisy-OR / Noisy-MAX / Ranked-Node structured CPTs), returning
the validated `BayesModel`, a fully populated `ModelCard` with `:elicited`
`ParameterProvenance` for every mechanism, an `ExpertElicitation.ElicitationProtocolCard`,
and any Cooke/IDEA/pooling diagnostics.

Accepts either an [`ecological_elicitation_benchmark`](@ref) named tuple directly or a
`BayesianNetworks.BayesNet` with explicit `priors` and `cpts` keyword specifications.

Requires `using ExpertElicitation` (activates weak-dependency extension
`EcologicalBayesianNetworksElicitationExt`). Throws [`MissingZooExtensionError`](@ref) if
`ExpertElicitation` is not loaded.
"""
function elicit_ecological_model(args...; kwargs...)
    ext = Base.get_extension(EcologicalBayesianNetworks,
                             :EcologicalBayesianNetworksElicitationExt)
    ext === nothing &&
        throw(MissingZooExtensionError(:elicit_ecological_model, :ExpertElicitation))
    return ext._elicit_ecological_model(args...; kwargs...)
end

"""
    elicit_cpt_model(model::BayesModel, ecpts; card = nothing, expert = "",
                     protocol = "", citation = "", notes = "",
                     atol = BayesianNetworks.DEFAULT_ATOL, renormalize = false)
        -> NamedTuple{(:model, :card)}

Validate compatibility of one or more `ExpertElicitation.ElicitedCPT` objects (a single
`ElicitedCPT` or a collection of `ElicitedCPT`s) against an existing ecological
`BayesModel`, bind them to their generating mechanisms, and return the updated `BayesModel`
together with an updated `ModelCard` recording `:elicited` `ParameterProvenance` for each
elicited mechanism.

Requires `using ExpertElicitation` (activates weak-dependency extension
`EcologicalBayesianNetworksElicitationExt`). Throws [`MissingZooExtensionError`](@ref) if
`ExpertElicitation` is not loaded.
"""
function elicit_cpt_model(args...; kwargs...)
    ext = Base.get_extension(EcologicalBayesianNetworks,
                             :EcologicalBayesianNetworksElicitationExt)
    ext === nothing &&
        throw(MissingZooExtensionError(:elicit_cpt_model, :ExpertElicitation))
    return ext._elicit_cpt_model(args...; kwargs...)
end
