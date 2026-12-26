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
