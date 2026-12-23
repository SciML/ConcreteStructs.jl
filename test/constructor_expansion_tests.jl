using ConcreteStructs
using Test

fixtures = (
    "inferred field" => """
        @concrete struct Inferred
            data
        end
        """,
    "body macro" => """
        @concrete mutable struct Marked{Flag}
            data
            @mark_body
        end
        """,
    "zero-argument inner constructor" => """
        @concrete mutable struct WithZero{Flag}
            data
            WithZero{Flag}() where {Flag} = new{Flag, Int}(0)
        end
        """,
    "terse with keyword defaults" => """
        @concrete terse Base.@kwdef mutable struct TerseDefaults{Flag}
            data = 5
            bounded <: Real = 1.5
        end
        """,
    "typed field" => """
        @concrete struct AlreadyTyped
            data::Int
        end
        """,
)

function expansion_text(source)
    expansion = macroexpand(@__MODULE__, Meta.parse(source); recursive = false)
    return replace(sprint(Meta.show_sexpr, expansion), pathof(ConcreteStructs) => "ConcreteStructs.jl")
end

# Captured on c7060f35 with only the package's source path normalized.
@testset "Const-free expansions match main" begin
    expected = split(chomp(read(joinpath(@__DIR__, "fixtures", "const-free-expansions.txt"), String)), "\n---\n")
    @test length(expected) == length(fixtures)
    for ((name, source), snapshot) in zip(fixtures, expected)
        @testset "$name" begin
            @test expansion_text(source) == snapshot
        end
    end
end
