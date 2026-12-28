using ConcreteStructs
using LinearAlgebra: Adjoint
using Suppressor
using Test

@concrete struct ValidatedInnerProbe{T}
    x::Vector{T}
    y
    function ValidatedInnerProbe(x::Vector{T}, y::S) where {T, S}
        y >= 0 || throw(ArgumentError("negative y"))
        return new{T, S}(x, y + 10)
    end
end

@concrete struct CollisionInnerProbe{T, S <: Union{Nothing, T}}
    x::Vector{T}
    y
    function CollisionInnerProbe{T, S}(x::Vector{T}, y::U) where {T, S <: Union{Nothing, T}, U}
        y >= 0 || throw(ArgumentError("negative y"))
        return new{T, S, U}(x, y + 10)
    end
end

@testset "user inner constructor dispatch" begin
    @test ValidatedInnerProbe([1.0], 2).y == 12
    @test_throws ArgumentError ValidatedInnerProbe([1.0], -1)
    @test ValidatedInnerProbe{Float64}([1.0], 2).y == 2
    @test CollisionInnerProbe{Float64, Float64}([1.0], 2).y == 12
    @test_throws ArgumentError CollisionInnerProbe{Float64, Float64}([1.0], -1)
end

# Test setup
@concrete struct Plain end
plain = Plain()

@concrete terse struct PlainTerse end
plain_terse = PlainTerse()

"test"
@concrete struct PlainDoc end
plain_doc = PlainDoc()

"test"
@concrete terse struct PlainTerseDoc end
plain_terse_doc = PlainTerseDoc()

@concrete struct Args
    a
    b
end
args = Args(1 + im, "hi")

@concrete terse struct ArgsTerse <: Number
    a
    b
end
args_terse = ArgsTerse(1 + im, "hi")

@concrete mutable struct SubtypedMutable <: Number
    a
    b
end
subtyped_mutable = SubtypedMutable(3.0, 4.0f0)

@concrete struct Partial{A}
    # Hey there, I'm a comment
    a::A

    "And I'm a docsctring"
    b
end
partial = Partial(:yo, 1 // 2)

@concrete mutable struct ConstructorMutable{iip, C}
    a
    b
    c::C
end
ConstructorMutable(a, b, c) = ConstructorMutable{true}(a, b, eltype(a)(c))
constructor_mutable = ConstructorMutable([1.0 + im, 2], 'r', 1.5)
constructor_mutable.b = 'h'

@concrete terse struct TerseSameType{A}
    a::A
    b::A
end
function TerseSameType(a::A, b::B) where {A, B}
    T = promote_type(A, B)
    return TerseSameType{T}(T(a), T(b))
end
terse_same_type = TerseSameType(1 + im, 5.0f0)

@concrete terse struct FullyParameterized{B}
    a::Symbol
    b::B
end
fully_parameterized = FullyParameterized(:sine, sin)

@concrete mutable struct ParameterizedSubtyped{T, N, B <: AbstractArray{T, N}} <: AbstractArray{T, N}
    a
    b::B
    c::T
end
parameterized_subtyped = ParameterizedSubtyped(:🏦, [1, 2, 3], 4)
Base.size(x::ParameterizedSubtyped) = size(x.b)
Base.getindex(x::ParameterizedSubtyped, i...) = x.b[i...]

@concrete terse struct HangingTypeParam{iip}
    a
    b
end
hanging_type_param = HangingTypeParam{true}(1, 2.0)

@concrete terse struct HangingTypeParam2{iip, B}
    a
    b::B
end
hanging_type_param2 = HangingTypeParam2{true}(1, 2.0)


Base.@kwdef @concrete struct KWDef
    a = "ayyy"
    b::Float64 = 4.0
    c <: Real = 3
    d
    e::Float64
    f <: Real
end
kwdef = KWDef(d = "hi", e = 2.0, f = 1 // 2)

@concrete mutable struct ConstTyped
    const fixed::String
    writable
end

@concrete mutable struct ConstBare
    const fixed
    writable
end

@concrete mutable struct ConstExplicit{T}
    const fixed::T
    writable
end

@concrete terse mutable struct ConstHanging{iip}
    const fixed
    writable
end

Base.@kwdef @concrete mutable struct ConstKWDef
    const a = "ayyy"
    const b::Float64 = 4.0
    const c <: Real = 3
    writable = :yo
end


# Run tests
@test_throws ErrorException args.a = 2 + im
@test_throws MethodError subtyped_mutable.a = "hi"

@test typeof(partial) |> isconcretetype
@test typeof(terse_same_type.a) === typeof(terse_same_type.b)
@test typeof(fully_parameterized.a) |> isconcretetype
@test eltype(parameterized_subtyped.b) === typeof(parameterized_subtyped.c)
@test typeof(kwdef) |> isconcretetype
@test (kwdef.a, kwdef.b, kwdef.c) === ("ayyy", 4.0, 3)

@test @capture_out(show(stdout, MIME("text/plain"), typeof(fully_parameterized))) == "FullyParameterized{typeof(sin)}"
@test @capture_out(show(stdout, FullyParameterized)) == "FullyParameterized"
@test @capture_out(show(stdout, hanging_type_param)) == "HangingTypeParam{true}(1, 2.0)"
@test @capture_out(show(stdout, MIME("text/plain"), ArgsTerse)) == "ArgsTerse"

@testset "const fields: $T" for (make, T) in (
        (() -> ConstTyped("a", 2), ConstTyped{Int}),
        (() -> ConstBare("a", 2), ConstBare{String, Int}),
        (() -> ConstExplicit("a", 2), ConstExplicit{String, Int}),
        (() -> ConstHanging{true}("a", 2), ConstHanging{true, String, Int}),
    )
    x = make()
    @test typeof(x) === T
    @test (x.fixed, x.writable) === ("a", 2)
    @test_throws ErrorException x.fixed = "a"
    x.writable = 3
    @test (x.fixed, x.writable) === ("a", 3)
end

@test_throws MethodError ConstTyped("a")

@testset "const fields with keyword defaults" begin
    x = ConstKWDef()
    @test typeof(x) === ConstKWDef{String, Int, Symbol}
    @test (x.a, x.b, x.c, x.writable) === ("ayyy", 4.0, 3, :yo)
    @test_throws ErrorException x.a = "ayyy"
end

@concrete mutable struct Guarded
    const limit::Int
    value

    function Guarded(limit::Int, value::T) where {T}
        0 <= value <= limit || throw(ArgumentError("out of range"))
        return new{T}(limit, value)
    end
end

guarded = Guarded(3, 2)
@test (guarded.limit, guarded.value) === (3, 2)
@test_throws ArgumentError Guarded(3, 4)

@concrete mutable struct BoundedGuarded
    const limit::Int
    value

    function (::Type{S})(limit::Int, value::T) where {S <: BoundedGuarded, T}
        0 <= value <= limit || throw(ArgumentError("out of range"))
        return new{T}(limit, value)
    end
end

bounded_guarded = BoundedGuarded(3, 2)
@test (bounded_guarded.limit, bounded_guarded.value) === (3, 2)
@test_throws ArgumentError BoundedGuarded(3, 4)
@test_throws ErrorException (bounded_guarded.limit = 5)

@concrete mutable struct BoundedGuardedShort
    const limit::Int
    value

    (::Type{S})(limit::Int, value::T) where {S <: BoundedGuardedShort, T} =
        0 <= value <= limit ? new{T}(limit, value) : throw(ArgumentError("out of range"))
end

bounded_guarded_short = BoundedGuardedShort(3, 2)
@test (bounded_guarded_short.limit, bounded_guarded_short.value) === (3, 2)
@test_throws ArgumentError BoundedGuardedShort(3, 4)
@test_throws ErrorException (bounded_guarded_short.limit = 5)

@concrete terse mutable struct UserInner
    const name
    count::Int

    UserInner(s::AbstractString) = new(String(s), 0)
end

user_inner = UserInner("name")
@test (user_inner.name, user_inner.count) === ("name", 0)

@concrete mutable struct InlineTypedInner{T}
    const name
    Base.@inline (::Type{InlineTypedInner{T}})(name::T) where {T} = new{T}(name)
end

@test InlineTypedInner{String}("name").name === "name"

macro pass_inner_ctor(ex)
    return esc(ex)
end

macro hidden_inner_ctor()
    return esc(
        quote
            function OpaqueGuard{T}(limit::Int, value::T) where {T}
                0 <= value <= limit || throw(ArgumentError("out of range"))
                return new{T}(limit, value)
            end
        end
    )
end

@concrete mutable struct Guard{T}
    const limit
    value::T
    Base.@constprop :aggressive function Guard{T}(limit::Int, value::T) where {T}
        0 <= value <= limit || throw(ArgumentError("out of range"))
        return new{T}(limit, value)
    end
end

@concrete mutable struct NamedGuard{T}
    const limit
    value::T
    function (ctor::Type{NamedGuard{T}})(limit::Int, value::T) where {T}
        0 <= value <= limit || throw(ArgumentError("out of range"))
        return new{T}(limit, value)
    end
end

@concrete mutable struct PassedGuard{T}
    const limit
    value::T
    @pass_inner_ctor function PassedGuard{T}(limit::Int, value::T) where {T}
        0 <= value <= limit || throw(ArgumentError("out of range"))
        return new{T}(limit, value)
    end
end

@concrete mutable struct OpaqueGuard{T}
    const limit
    value::T
    @hidden_inner_ctor
end

@concrete mutable struct StaticGuard{T}
    const limit
    value::T
    Base.@static if true
        function StaticGuard{T}(limit::Int, value::T) where {T}
            0 <= value <= limit || throw(ArgumentError("out of range"))
            return new{T}(limit, value)
        end
    end
end

@concrete mutable struct NamedPlain
    const tag
    (ctor::Type{NamedPlain})(tag) = new(tag)
end

@concrete mutable struct SubtypeGuard{T}
    const limit
    value::T
    function (::Type{<:SubtypeGuard{T}})(limit::Int, value::T) where {T}
        0 <= value <= limit || throw(ArgumentError("out of range"))
        return new{T}(limit, value)
    end
end

@concrete mutable struct SubtypeNamedGuard{T}
    const limit
    value::T
    function (ctor::Type{<:SubtypeNamedGuard{T}})(limit::Int, value::T) where {T}
        0 <= value <= limit || throw(ArgumentError("out of range"))
        return new{T}(limit, value)
    end
end

@concrete mutable struct BoundedGuard{T}
    const limit
    value::T
    function (::Type{S})(limit::Int, value::T) where {T, S <: BoundedGuard{T}}
        0 <= value <= limit || throw(ArgumentError("out of range"))
        return new{T}(limit, value)
    end
end

const CtorAlias = Type

@concrete mutable struct AliasGuard{T}
    const limit
    value::T
    function (::CtorAlias{AliasGuard{T}})(limit::Int, value::T) where {T}
        0 <= value <= limit || throw(ArgumentError("out of range"))
        return new{T}(limit, value)
    end
end

@testset "const inner constructors: $T" for (make, bad, T) in (
        (() -> Guard{Float64}(3, 2.0), () -> Guard{Float64}(3, 4.0), Guard{Float64}),
        (() -> NamedGuard{Float64}(3, 2.0), () -> NamedGuard{Float64}(3, 4.0), NamedGuard{Float64}),
        (() -> PassedGuard{Float64}(3, 2.0), () -> PassedGuard{Float64}(3, 4.0), PassedGuard{Float64}),
        (() -> OpaqueGuard{Float64}(3, 2.0), () -> OpaqueGuard{Float64}(3, 4.0), OpaqueGuard{Float64}),
        (() -> StaticGuard{Float64}(3, 2.0), () -> StaticGuard{Float64}(3, 4.0), StaticGuard{Float64}),
        (() -> SubtypeGuard{Float64}(3, 2.0), () -> SubtypeGuard{Float64}(3, 4.0), SubtypeGuard{Float64}),
        (
            () -> SubtypeNamedGuard{Float64}(3, 2.0),
            () -> SubtypeNamedGuard{Float64}(3, 4.0),
            SubtypeNamedGuard{Float64},
        ),
        (
            () -> BoundedGuard{Float64}(3, 2.0),
            () -> BoundedGuard{Float64}(3, 4.0),
            BoundedGuard{Float64},
        ),
        (() -> AliasGuard{Float64}(3, 2.0), () -> AliasGuard{Float64}(3, 4.0), AliasGuard{Float64}),
    )
    x = make()
    @test typeof(x) === T
    @test (x.limit, x.value) === (3, 2.0)
    @test_throws ArgumentError bad()
    @test_throws ErrorException (x.limit = 5)
end

named_plain = NamedPlain("a")
@test typeof(named_plain) === NamedPlain
@test named_plain.tag === "a"
@test_throws ErrorException (named_plain.tag = "b")
