using JET
using EcologicalBayesianNetworks
using Test

@testset "JET static analysis" begin
    JET.test_package(EcologicalBayesianNetworks; target_modules = (EcologicalBayesianNetworks,), toplevel_logger = nothing)
end
