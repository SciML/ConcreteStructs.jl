using ConcreteStructs
using Test

@concrete struct Foo4{T}
    x <: Vector{T}
end
f4 = Foo4(zeros(1))
@test typeof(f4) === Foo4{Float64, Vector{Float64}}
@test typeof(Foo4{Float64}(zeros(1))) === Foo4{Float64, Vector{Float64}}

@concrete struct Foo5{T}
    x::Vector{T}
    y
end
f5 = Foo5(zeros(1), 2)
@test typeof(f5) === Foo5{Float64, Int}
@test typeof(Foo5{Float64}(zeros(1), 2)) === Foo5{Float64, Int}

@concrete struct RegFoo{T, S}
    x <: Vector{T}
    y
end
@test typeof(RegFoo{Float64, Int}(zeros(1), 2)) ===
    RegFoo{Float64, Int, Vector{Float64}, Int}

@concrete struct SubT{T}
    x::Vector{<:T}
    y
end
@test typeof(SubT([1.0], 2)) === SubT{Float64, Int}
@test typeof(SubT{Real}([1.0], 2)) === SubT{Real, Int}

@concrete struct TypeSub{T}
    x::Type{<:T}
    y
end
@test typeof(TypeSub(Int, 1)) === TypeSub{Int, Int}
@test typeof(TypeSub{Real}(Int, 1)) === TypeSub{Real, Int}
@test typeof(TypeSub{Any}(Int, 1)) === TypeSub{Any, Int}

@concrete struct ValWithTuple{T}
    x::Tuple{T, T}
    y
end
@test typeof(ValWithTuple{Real}((1, 2.0), :a)) === ValWithTuple{Real, Symbol}

@concrete struct TwoParamVec{T}
    x::Vector{T}
    y::Vector{T}
    z
end
@test typeof(TwoParamVec{Real}(Real[1.0], Real[2.0], :a)) === TwoParamVec{Real, Symbol}

@concrete struct PrefixWithHanging{iip, T}
    x <: Vector{T}
    y
end
@test typeof(PrefixWithHanging{true}(zeros(1), 2)) ===
    PrefixWithHanging{true, Float64, Vector{Float64}, Int}
@test typeof(PrefixWithHanging{true, Float64}(zeros(1), 2)) ===
    PrefixWithHanging{true, Float64, Vector{Float64}, Int}

@concrete struct NestSubBound{T}
    x <: Vector{Vector{T}}
end
@test typeof(NestSubBound([[1.0]])) === NestSubBound{Float64, Vector{Vector{Float64}}}

@concrete struct NestedSub{T}
    x::Vector{<:AbstractVector{T}}
    y
end
@test typeof(NestedSub([[1.0]], 2)) === NestedSub{Float64, Int}

module UnboundArgsCheck
    using ConcreteStructs

    @concrete struct MaybeVal{T}
        x::Union{Nothing, T}
        y
    end
    @concrete struct MaybeVec{T}
        x::Union{Nothing, Vector{T}}
        y
    end
    @concrete struct Either{A, B}
        x::Union{A, B}
        y
    end
    @concrete struct BaseUnion{T}
        x::Base.Union{Nothing, T}
        y
    end
    @concrete struct CoreUnion{T}
        x::Core.Union{Nothing, T}
        y
    end
    @concrete struct SubBoundUnionOnly{T}
        x <: Union{Nothing, T}
    end
    @concrete struct SubBoundUnion{T}
        x <: Union{Nothing, T}
        y
    end
    @concrete struct VarargHolder{T}
        x::Tuple{Vararg{T}}
        y
    end
    @concrete struct TupVar{T, U}
        x::Tuple{T, Vararg{U}}
        y
    end
    @concrete struct NTupleHolder{N, T}
        x::NTuple{N, T}
        y
    end
    @concrete struct SubBoundNTuple{N, T}
        x <: NTuple{N, T}
        y
    end
    @concrete struct VecUnion{T}
        x::Vector{Union{Nothing, T}}
        y
    end
    @concrete struct PairUnion{T, S}
        x::Pair{T, Union{Nothing, S}}
        y
    end
    @concrete struct SupT{T}
        x::Vector{>:T}
        y
    end
end

@testset "non-binding type expressions" begin
    @test isempty(Test.detect_unbound_args(UnboundArgsCheck))
    @test isempty(Test.detect_ambiguities(UnboundArgsCheck))
    @test typeof(UnboundArgsCheck.MaybeVal{Float64}(nothing, 1)) ===
        UnboundArgsCheck.MaybeVal{Float64, Int}
    @test typeof(UnboundArgsCheck.MaybeVec{Float64}(nothing, 1)) ===
        UnboundArgsCheck.MaybeVec{Float64, Int}
    @test typeof(UnboundArgsCheck.Either{Int, String}(1, :a)) ===
        UnboundArgsCheck.Either{Int, String, Symbol}
    @test typeof(UnboundArgsCheck.BaseUnion{Float64}(nothing, 1)) ===
        UnboundArgsCheck.BaseUnion{Float64, Int}
    @test typeof(UnboundArgsCheck.CoreUnion{Float64}(nothing, 1)) ===
        UnboundArgsCheck.CoreUnion{Float64, Int}
    @test typeof(UnboundArgsCheck.SubBoundUnionOnly{Float64}(nothing)) ===
        UnboundArgsCheck.SubBoundUnionOnly{Float64, Nothing}
    @test typeof(UnboundArgsCheck.SubBoundUnion{Float64}(nothing, 1)) ===
        UnboundArgsCheck.SubBoundUnion{Float64, Nothing, Int}
    @test typeof(UnboundArgsCheck.VarargHolder{Float64}((), :a)) ===
        UnboundArgsCheck.VarargHolder{Float64, Symbol}
    @test typeof(UnboundArgsCheck.TupVar{Int, Float64}((1,), :a)) ===
        UnboundArgsCheck.TupVar{Int, Float64, Symbol}
    @test typeof(UnboundArgsCheck.NTupleHolder{0, Float64}((), :a)) ===
        UnboundArgsCheck.NTupleHolder{0, Float64, Symbol}
    @test typeof(UnboundArgsCheck.SubBoundNTuple{0, Float64}((), :a)) ===
        UnboundArgsCheck.SubBoundNTuple{0, Float64, Tuple{}, Symbol}
    @test typeof(UnboundArgsCheck.VecUnion{Float64}(Union{Nothing, Float64}[nothing], 1)) ===
        UnboundArgsCheck.VecUnion{Float64, Int}
    @test typeof(UnboundArgsCheck.PairUnion{Int, Float64}(Pair{Int, Union{Nothing, Float64}}(1, nothing), :a)) ===
        UnboundArgsCheck.PairUnion{Int, Float64, Symbol}
    @test typeof(UnboundArgsCheck.SupT{Float64}(Any[1.0], :a)) ===
        UnboundArgsCheck.SupT{Float64, Symbol}
end

const _Maybe{T} = Union{Nothing, T}
const _MyVararg{T} = Tuple{Vararg{T}}

@concrete struct AliasMaybe{T}
    x::_Maybe{T}
    y
end
@concrete struct AliasVararg{T}
    x::_MyVararg{T}
    y
end
@test typeof(AliasMaybe{Float64}(nothing, 1)) === AliasMaybe{Float64, Int}
@test typeof(AliasVararg{Float64}((), :a)) === AliasVararg{Float64, Symbol}
@test isempty(Test.detect_ambiguities(@__MODULE__))
