using Test
using BayesianNetworks
using BayesianNetworkInference
using InfluenceDiagrams
using EcologicalBayesianNetworks
using EcologicalInterfaces
using ExpertElicitation
using BayesianNetworkLearning: BayesianNetworkLearning, BNGraph, DiscreteDataset,
                               DiscreteBNFit

@testset "EcologicalBayesianNetworks live bridges" begin
    @test Base.get_extension(EcologicalBayesianNetworks,
                             :EcologicalBayesianNetworksLearningExt) !== nothing
    @test Base.get_extension(EcologicalBayesianNetworks,
                             :EcologicalBayesianNetworksElicitationExt) !== nothing

    @testset "BayesianNetworkLearning extension: structure + parameter learning" begin
        bench = ecological_benchmark_dataset(:estuary_bloom; n=1200, seed=101)
        for sm in (:hc, :tabu, :ges, :pc)
            res = learn_ecological_model(bench; structure_method=sm, score=:bic, iss=1.0)
            @test res.model isa BayesModel
            @test res.card isa ModelCard
            @test res.fit isa DiscreteBNFit
            @test res.structure !== nothing
            @test validate(res.model; closed=true, unique_names=true,
                           semantics=true) === nothing
            @test isempty(BayesianNetworks.undocumented_mechanisms(res.card))
            @test all(p.source_type === :empirical for p in values(res.card.provenance))
            @test haskey(res.card.validation_scores, :bic)
            @test haskey(res.card.validation_scores, :bdeu)
            @test haskey(res.card.validation_scores, :log_likelihood)
            @test res.card.endpoint == "AlgalBloom"

            # Inferred marginal agrees with truth model
            p_learned = posterior(res.model, :AlgalBloom)[:bloom]
            p_truth = posterior(bench.truth_model, :AlgalBloom)[:bloom]
            @test isapprox(p_learned, p_truth; atol=0.05)
        end

        # Fixed-DAG fitting on the 7-node reference habitat network
        hbench = ecological_benchmark_dataset(:habitat; n=1500, seed=202)
        for pm in (:bayes, :mle)
            res = learn_ecological_model(hbench; dag=reference_habitat_bn(),
                                         parameter_method=pm, iss=1.0)
            @test res.structure === nothing
            @test isempty(BayesianNetworks.undocumented_mechanisms(res.card))
            p_occ = posterior(res.model, :Occupancy)[:present]
            p_ref = posterior(reference_habitat_model(), :Occupancy)[:present]
            @test isapprox(p_occ, p_ref; atol=0.05)
        end

        # Missing-data EM parameter learning (:auto selects :em)
        miss_bloom = Vector{Union{Missing,Symbol}}(collect(bench.data.AlgalBloom))
        for i in 1:10:length(miss_bloom)
            miss_bloom[i] = missing
        end
        miss_table = (Rainfall=bench.data.Rainfall,
                      NutrientRunoff=bench.data.NutrientRunoff,
                      AlgalBloom=miss_bloom)
        res_em = learn_ecological_model(miss_table; dag=bench.truth_model,
                                        states=bench.states, parameter_method=:auto,
                                        iss=1.0)
        @test res_em.fit.method === :em
        @test isempty(BayesianNetworks.undocumented_mechanisms(res_em.card))
        @test isapprox(posterior(res_em.model, :AlgalBloom)[:bloom],
                       posterior(bench.truth_model, :AlgalBloom)[:bloom]; atol=0.06)

        # Sequential Bayesian conjugate updating: exact Dirichlet-Multinomial check
        prior_m = bench.truth_model
        prior_card = model_card(prior_m; name=:estuary_prior,
                                decision_context="Prior estuary model",
                                endpoint="AlgalBloom")
        # 50 consecutive wet-rainfall / high-runoff / bloom observations
        n_new = 50
        obs_table = (Rainfall=fill(:wet, n_new),
                     NutrientRunoff=fill(:high, n_new),
                     AlgalBloom=fill(:bloom, n_new))
        iss_prior = 10.0
        upd = update_ecological_model(prior_m, obs_table; iss=iss_prior, card=prior_card,
                                      dataset_name="2026_monitoring")
        @test validate(upd.model; closed=true, unique_names=true,
                       semantics=true) === nothing
        @test isempty(BayesianNetworks.undocumented_mechanisms(upd.card))
        @test upd.card.decision_context == "Prior estuary model"
        @test upd.card.endpoint == "AlgalBloom"
        # Exact conjugate posterior for root P(Rainfall = wet): (10 * 0.45 + 50) / (10 + 50)
        expected_p_wet = (iss_prior * 0.45 + n_new) / (iss_prior + n_new)
        @test isapprox(posterior(upd.model, :Rainfall)[:wet], expected_p_wet; atol=1e-12)
        # Exact conjugate posterior for P(AlgalBloom = bloom | NutrientRunoff = high):
        # (10 * 0.80 + 50) / (10 + 50)
        expected_p_bloom_hi = (iss_prior * 0.80 + n_new) / (iss_prior + n_new)
        @test isapprox(posterior(upd.model, :AlgalBloom;
                                 evidence=Dict(:NutrientRunoff => :high))[:bloom],
                       expected_p_bloom_hi; atol=1e-12)
    end

    @testset "ExpertElicitation extension: Cooke + IDEA + Pooling + Structured CPTs" begin
        eb = ecological_elicitation_benchmark(:riparian_restoration)
        for pool_method in (:linear, :logarithmic, :median)
            res = elicit_ecological_model(eb; pooling=pool_method,
                                          facilitator="Catchment Ecologist")
            @test res.model isa BayesModel
            @test res.card isa ModelCard
            @test res.protocol_card isa ElicitationProtocolCard
            @test res.cooke isa CookeResult
            @test validate(res.model; closed=true, unique_names=true,
                           semantics=true) === nothing
            @test isempty(BayesianNetworks.undocumented_mechanisms(res.card))
            @test all(p.source_type === :elicited for p in values(res.card.provenance))
            @test res.card.endpoint == "FishPersistence"
            @test res.protocol_card.n_rounds == 2
            @test res.protocol_card.n_seed_questions == 8
            @test res.protocol_card.aggregation_method === pool_method

            # Well-calibrated ecologist_a strictly outweights overconfident ecologist_c
            w = Dict(res.cooke.experts[i] => res.cooke.global_weights[i]
                     for i in eachindex(res.cooke.experts))
            @test w[:ecologist_a] > w[:ecologist_c]
            @test sum(values(w)) ≈ 1.0 atol = 1e-12

            # Cain anchor CPTs reproduced exactly in bound BayesModel
            p_best = posterior(res.model, :HabitatCondition;
                               evidence=Dict(:Flow => :high, :Riparian => :intact))
            @test isapprox(p_best[:good], 0.80; atol=1e-12)
            @test isapprox(p_best[:moderate], 0.15; atol=1e-12)
            @test isapprox(p_best[:poor], 0.05; atol=1e-12)

            p_worst = posterior(res.model, :HabitatCondition;
                                evidence=Dict(:Flow => :low, :Riparian => :degraded))
            @test isapprox(p_worst[:good], 0.05; atol=1e-12)
            @test isapprox(p_worst[:poor], 0.70; atol=1e-12)

            # High flow improves fish persistence strictly over low flow
            p_hi = posterior(res.model, :FishPersistence;
                             evidence=Dict(:Flow => :high))[:persists]
            p_lo = posterior(res.model, :FishPersistence;
                             evidence=Dict(:Flow => :low))[:persists]
            @test p_hi > p_lo
        end

        # Custom BayesNet with Noisy-OR and Ranked-Node CPT elicitation
        bn2 = bayesnet(:Fire => [:absent, :present],
                       :Drought => [:absent, :present],
                       :Stress => [:absent, :present],
                       :CanopyLoss => [:low, :medium, :high];
                       mechanisms=[:Stress => (:Fire, :Drought),
                                   :CanopyLoss => :Stress])
        res2 = elicit_ecological_model(bn2;
                                       priors=Dict(:Fire => [0.8, 0.2],
                                                   :Drought => [0.7, 0.3]),
                                       cpts=Dict(:Stress => (method=:noisy_or,
                                                             cause_names=[:Fire, :Drought],
                                                             cause_probs=[0.75, 0.60],
                                                             leak=0.05,
                                                             child_states=[:absent,
                                                                           :present],
                                                             parent_states=[[:absent,
                                                                             :present],
                                                                            [:absent,
                                                                             :present]]),
                                                 :CanopyLoss => (method=:ranked_node,
                                                                 parent_states=[:Stress => [:absent,
                                                                                            :present]],
                                                                 child_states=[:low,
                                                                               :medium,
                                                                               :high],
                                                                 variance=0.05)),
                                       name=:forest_stress,
                                       endpoint="CanopyLoss",)
        @test validate(res2.model; closed=true, unique_names=true,
                       semantics=true) === nothing
        @test isempty(BayesianNetworks.undocumented_mechanisms(res2.card))
        # Noisy-OR leak check: P(Stress = present | Fire = absent, Drought = absent) = 0.05
        @test isapprox(posterior(res2.model, :Stress;
                                 evidence=Dict(:Fire => :absent,
                                               :Drought => :absent))[:present],
                       0.05; atol=1e-12)
        # Noisy-OR combined check: 1 - (1 - 0.05)(1 - 0.75)(1 - 0.60) = 1 - 0.095 = 0.905
        @test isapprox(posterior(res2.model, :Stress;
                                 evidence=Dict(:Fire => :present,
                                               :Drought => :present))[:present],
                       0.905; atol=1e-12)

        # elicit_cpt_model binds a single ElicitedCPT onto an existing zoo model
        base_m = reference_habitat_model()
        base_card = model_card("reference_habitat_bn")
        ecpt_occ = cain_cpt([:HabitatQuality => [:poor, :good]], [:absent, :present],
                            [0.85, 0.15], [0.10, 0.90], [[0.10, 0.90]];
                            child_name=:Occupancy)
        bound = elicit_cpt_model(base_m, ecpt_occ; card=base_card,
                                 expert="Regional Fauna Panel",
                                 protocol="Cain anchor update")
        @test isapprox(posterior(bound.model, :Occupancy;
                                 evidence=Dict(:HabitatQuality => :good))[:present],
                       0.90; atol=1e-12)
        @test bound.card.provenance[:Occupancy_mechanism].source_type === :elicited
        @test bound.card.provenance[:Climate_mechanism].source_type === :literature

        # Incompatible CPT throws ArgumentError
        bad_ecpt = cain_cpt([:WrongParent => [:a, :b]], [:absent, :present],
                            [0.8, 0.2], [0.2, 0.8], [[0.2, 0.8]];
                            child_name=:Occupancy)
        @test_throws ArgumentError elicit_cpt_model(base_m, bad_ecpt)
    end

    @testset "Full Marcot life-cycle: Elicit -> Infer -> Empirical Update" begin
        eb = ecological_elicitation_benchmark(:riparian_restoration)
        el = elicit_ecological_model(eb; pooling=:linear)
        p_prior = posterior(el.model, :FishPersistence)[:persists]

        # Simulate field monitoring data with strongly favourable flow & persistence
        field_data = (Flow=fill(:high, 40),
                      Riparian=fill(:intact, 40),
                      HabitatCondition=fill(:good, 40),
                      FishPersistence=fill(:persists, 40))
        upd = update_ecological_model(el.model, field_data; iss=10.0, card=el.card,
                                      dataset_name="field_survey_2026")
        p_post = posterior(upd.model, :FishPersistence)[:persists]
        @test p_post > p_prior
        @test isempty(BayesianNetworks.undocumented_mechanisms(upd.card))
        @test upd.card.elicitation_protocol == el.card.elicitation_protocol
    end
end
