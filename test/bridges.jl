@testset "model cards, benchmarks, and bridge stubs" begin
    @testset "populated ModelCard for built-in and published models" begin
        for name in (
                "reference_habitat_bn", "reference_grazing_id",
                "native_fish_v1", "waterhole_fence",
            )
            card = model_card(name)
            @test card isa ModelCard
            @test isempty(BayesianNetworks.undocumented_mechanisms(card))
            @test !isempty(card.decision_context)
            @test !isempty(card.endpoint)
            @test !isempty(card.license)
            @test !isempty(card.provenance)
            for p in values(card.provenance)
                @test p isa ParameterProvenance
                @test p.source_type === :literature
            end
            # Round-trip through JSON card serialisation
            s = BayesianNetworks.json_card(card)
            parsed = BayesianNetworks.parse_json_card(s)
            @test parsed !== nothing
            @test parsed.name == card.name
            @test parsed.endpoint == card.endpoint
            @test isempty(BayesianNetworks.undocumented_mechanisms(parsed))
        end

        # Reference habitat card carries rich state definitions and SPEC §45 context
        hcard = model_card("reference_habitat_bn")
        @test hcard.endpoint == "Occupancy"
        @test all(!isempty(v) for v in values(hcard.state_definitions))
        @test occursin("SPEC", hcard.elicitation_protocol)

        # Grazing influence diagram card carries decision context
        gcard = model_card("reference_grazing_id")
        @test gcard.endpoint == "Biodiversity"
        @test occursin("grazing", lowercase(gcard.decision_context))

        # Keyword overrides work on both BayesModel and InfluenceDiagramModel
        ov = model_card(
            reference_habitat_model(); name = :custom_habitat,
            decision_context = "Site-specific override", license = "MIT"
        )
        @test ov.name === :custom_habitat
        @test ov.decision_context == "Site-specific override"
        @test ov.license == "MIT"

        id_card = model_card(reference_grazing_id())
        @test occursin("GrazingManagement", id_card.decision_context)
    end

    @testset "ecological benchmark datasets" begin
        for bname in (:habitat, :riparian_health, :estuary_bloom)
            b1 = ecological_benchmark_dataset(bname; n = 120, seed = 17)
            b2 = ecological_benchmark_dataset(bname; n = 120, seed = 17)
            @test b1.name === bname
            @test b1.data == b2.data
            @test !isempty(b1.endpoint)
            @test !isempty(b1.truth_edges)
            @test validate(
                b1.truth_model; closed = true, unique_names = true,
                semantics = true
            ) === nothing
            for (v, st) in pairs(b1.states)
                col = getproperty(b1.data, v)
                @test length(col) == 120
                @test all(x -> x in st, col)
            end
        end
        @test_throws ArgumentError ecological_benchmark_dataset(:unknown_dataset)
        @test_throws ArgumentError ecological_benchmark_dataset(:habitat; n = 0)
    end

    @testset "ecological elicitation benchmark" begin
        eb = ecological_elicitation_benchmark(:riparian_restoration)
        @test eb.name === :riparian_restoration
        @test validate(eb.syntax; closed = true, unique_names = true) === nothing
        @test length(eb.seed_questions) == 8
        @test length(eb.expert_assessments) == 3
        @test haskey(eb.idea_priors, :Flow) && haskey(eb.idea_priors, :Riparian)
        @test haskey(eb.cain_cpts, :HabitatCondition) &&
            haskey(eb.cain_cpts, :FishPersistence)
        @test eb.endpoint == "FishPersistence"
        @test_throws ArgumentError ecological_elicitation_benchmark(:no_such_scenario)
    end

    @testset "MissingZooExtensionError stubs" begin
        @test MissingZooExtensionError <: ZooError
        @test MissingZooExtensionError <: BayesNetError
        err = MissingZooExtensionError(:learn_ecological_model, :BayesianNetworkLearning)
        msg = sprint(showerror, err)
        @test occursin("MissingZooExtensionError", msg)
        @test occursin("BayesianNetworkLearning", msg)

        if Base.get_extension(
                EcologicalBayesianNetworks,
                :EcologicalBayesianNetworksLearningExt
            ) === nothing
            ds = ecological_benchmark_dataset(:estuary_bloom; n = 20)
            @test_throws MissingZooExtensionError learn_ecological_model(ds)
            @test_throws MissingZooExtensionError update_ecological_model(
                reference_habitat_model(),
                ds
            )
        end
        if Base.get_extension(
                EcologicalBayesianNetworks,
                :EcologicalBayesianNetworksElicitationExt
            ) === nothing
            eb = ecological_elicitation_benchmark(:riparian_restoration)
            @test_throws MissingZooExtensionError elicit_ecological_model(eb)
            @test_throws MissingZooExtensionError elicit_cpt_model(
                reference_habitat_model(),
                nothing
            )
        end
    end
end
