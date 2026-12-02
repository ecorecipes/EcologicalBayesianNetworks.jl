using Aqua
using EcologicalBayesianNetworks
using Test

@testset "Aqua.jl quality checks" begin
    Aqua.test_all(EcologicalBayesianNetworks)
end
