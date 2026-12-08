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
@test typeof(f5) === Foo5{Float64, Int64}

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
