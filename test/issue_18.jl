using ConcreteStructs
using Test

@concrete struct Foo4{T}
    x <: Vector{T}
end
f4 = Foo4(zeros(1))
@test typeof(f4) === Foo4{Float64, Vector{Float64}}

@concrete struct Foo5{T}
    x::Vector{T}
    y
end
f5 = Foo5(zeros(1), 2)
@test typeof(f5) === Foo5{Float64, Int}

Base.@kwdef @concrete struct Foo6{T}
    x <: Vector{T} = zeros(1)
end
@test typeof(Foo6()) === Foo6{Float64, Vector{Float64}}
@test typeof(Foo6(x = zeros(3))) === Foo6{Float64, Vector{Float64}}
@test typeof(Foo6{Int, Vector{Int}}()) === Foo6{Int, Vector{Int}}
@test typeof(Foo6{Int, Vector{Int}}(x = zeros(2))) === Foo6{Int, Vector{Int}}

Base.@kwdef @concrete struct Foo7{T}
    x::Vector{T} = zeros(2)
    y = 0.0
end
@test typeof(Foo7()) === Foo7{Float64, Float64}
@test typeof(Foo7{Int, Int}()) === Foo7{Int, Int}
@test typeof(Foo7(y = zeros(2))) === Foo7{Float64, Vector{Float64}}
@test typeof(Foo7{Int, Vector{Int}}(x = zeros(2), y = zeros(2))) === Foo7{Int, Vector{Int}}

Base.@kwdef @concrete struct InnerKeyword{T}
    x::T = 1.5
    y = 2
    InnerKeyword(x, y, ::Val{:custom}) = new{typeof(x), typeof(y)}(2x, 2y)
end
inner_keyword = InnerKeyword(y = 4)
@test typeof(inner_keyword) === InnerKeyword{Float64, Int}
@test (inner_keyword.x, inner_keyword.y) === (1.5, 4)
inner_keyword_full = InnerKeyword{Float64, Int}(y = 4)
@test (inner_keyword_full.x, inner_keyword_full.y) === (1.5, 4)
inner_custom = InnerKeyword(1, 3, Val(:custom))
@test typeof(inner_custom) === InnerKeyword{Int, Int}
@test (inner_custom.x, inner_custom.y) === (2, 6)

Base.@kwdef @concrete struct OptionalKeyword{T}
    x::Union{Nothing, T} = nothing
    y = 2
end
optional_partial = OptionalKeyword{Int}(nothing, 2)
optional_keyword = OptionalKeyword{Int, Int}()
@test typeof(optional_partial) === OptionalKeyword{Int, Int}
@test typeof(optional_keyword) === OptionalKeyword{Int, Int}
@test (optional_partial.x, optional_partial.y) === (nothing, 2)
@test (optional_keyword.x, optional_keyword.y) === (nothing, 2)
@test OptionalKeyword(3, 4).x === 3

Base.@kwdef @concrete struct CustomFull{T}
    x::T = -3
    y = 1
    CustomFull{A, B}(x, y) where {A, B} = new{A, B}(abs(x), y)
end
@test CustomFull{Int, Int}(-3, 1).x === 3
@test CustomFull{Int, Int}().x === 3

@concrete struct CustomInferred{T}
    x::Vector{T}
    y
    function CustomInferred(x::Vector{A}, y::B) where {A, B}
        return new{A, B}(reverse(x), y)
    end
end
@test CustomInferred([1, 2], :tag).x == [2, 1]

@concrete struct DefaultedInner{T}
    x::T
    y
    DefaultedInner{A, B}(x, y, normalize::Bool = true) where {A, B} =
        new{A, B}(normalize ? abs(x) : x, y)
end
@test DefaultedInner{Int, Int}(-3, 1).x === 3
@test DefaultedInner{Int, Int}(-3, 1, false).x === -3

@concrete struct AnnotatedInner{T}
    x::T
    y
    @inline function AnnotatedInner{A, B}(x, y, normalize::Bool = true) where {A, B}
        new{A, B}(normalize ? abs(x) : x, y)
    end
end
@test AnnotatedInner{Int, Int}(-3, 1).x === 3

@concrete struct SameArity{T}
    x::T
    y
    SameArity(x::AbstractString, y) = new{String, typeof(y)}(uppercase(x), y)
end
@test SameArity("ab", :tag).x === "AB"
@test SameArity(1.5, :tag).x === 1.5
@test typeof(SameArity(1.5, :tag)) === SameArity{Float64, Symbol}

@concrete struct OptionalWithWitness{T}
    x::Union{Nothing, Vector{T}}
    witness::T
    y
end
optional_witness = OptionalWithWitness(nothing, 1.5, :tag)
@test optional_witness.x === nothing
@test typeof(optional_witness) === OptionalWithWitness{Float64, Symbol}

@concrete struct OuterWithFallback{T}
    x::Vector{T}
    y
end
OuterWithFallback(x::Vector{T}, y::Y) where {T, Y} =
    OuterWithFallback{T}(reverse(x), y)
@test OuterWithFallback([1, 2], :tag).x == [2, 1]

@concrete struct MaybeVectors{T}
    x::Union{Nothing, Vector{T}}
    y
end
MaybeVectors(x, y) = MaybeVectors{Int}(x, y)
@test MaybeVectors(nothing, :tag) isa MaybeVectors{Int, Symbol}
@test MaybeVectors(Float32[1], :tag) isa MaybeVectors{Float32, Symbol}
