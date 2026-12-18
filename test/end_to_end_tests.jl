using ConcreteStructs
using LinearAlgebra: Adjoint
using Suppressor
using Test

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

macro mark_body()
    return Expr(:block)
end

@concrete mutable struct Marked{Flag}
    data
    @mark_body
end

@concrete terse mutable struct WithZero{Flag}
    data
    WithZero{Flag}() where {Flag} = new{Flag, Int}(0)
end

@testset "Const-free constructors with an authored body" begin
    @test Marked{true}(5).data === 5
    @test WithZero{true}(5).data === 5
    @test WithZero{true}().data === 0
end

macro make_const_inner(name)
    return esc(:($name(value::T) where {T} = new{T}(:key, value)))
end

@static if VERSION >= v"1.8"
    Base.@kwdef @concrete mutable struct ConstDefaults{T}
        const fixed::T = "fixed"
        writable = 1
        bounded <: Real = 2.5
        const bounded_const <: Real = 1.5
    end

    @concrete mutable struct ConstArity
        const fixed::String
        writable
    end

    @concrete terse mutable struct ConstTerse{Flag}
        const fixed
        writable
    end

    @concrete mutable struct ConstInner{T}
        const token
        value::T
        ConstInner(value::T) where {T} = new{T}(:key, value)
    end

    @concrete mutable struct ConstConverts
        const token
        value::Int
    end

    @concrete mutable struct ParametricConstConverts{T}
        const token
        value::T
    end

    @concrete mutable struct NestedConst{T}
        const token
        value::Vector{T}
    end

    @concrete mutable struct ConstMacroInner{T}
        const token
        value::T
        @make_const_inner ConstMacroInner
    end

    Base.@kwdef @concrete mutable struct CheckedTypedConst
        const token::Symbol = :ok
        payload = 1
        function CheckedTypedConst(token::Symbol, payload)
            token === :ok || throw(ArgumentError("invalid token"))
            return new{typeof(payload)}(token, payload)
        end
    end

    @concrete terse mutable struct CheckedBareConst{Flag}
        const token
        payload
        function CheckedBareConst{Flag}(token, payload) where {Flag}
            token === :ok || throw(ArgumentError("invalid token"))
            return new{Flag, typeof(payload)}(token, payload)
        end
    end

    @concrete mutable struct ConstMacroInferred
        const token
        value
        @make_const_inner ConstMacroInferred
    end

    const computed_field_type_calls = Ref(0)
    computed_field_type() = isodd(computed_field_type_calls[] += 1) ? Any : Int

    mutable struct NativeComputedConst
        const token
        value::computed_field_type()
    end
    native_field_type_calls = computed_field_type_calls[]
    computed_field_type_calls[] = 0

    @concrete mutable struct ComputedConst
        const token
        value::computed_field_type()
    end

    @testset "Mutable const fields with defaults" begin
        defaults = ConstDefaults()
        @test typeof(defaults) === ConstDefaults{String, Int, Float64, Float64}
        @test (defaults.fixed, defaults.writable, defaults.bounded) === ("fixed", 1, 2.5)
        @test defaults.bounded_const === 1.5
        @test fieldtype(typeof(defaults), :bounded_const) === Float64
        @test_throws MethodError ConstDefaults(bounded_const = :invalid)
        @test_throws ErrorException defaults.fixed = "replacement"
        @test defaults.fixed === "fixed"
        defaults.writable = 2
        @test defaults.writable === 2
    end

    @testset "Positional constructors with const fields" begin
        @test_throws MethodError ConstArity("short call")
        value = ConstArity("fixed", 1)
        @test (value.fixed, value.writable) === ("fixed", 1)

        terse = ConstTerse{true}(:fixed, 2)
        @test typeof(terse) === ConstTerse{true, Symbol, Int}
        @test (terse.fixed, terse.writable) === (:fixed, 2)
    end

    @testset "User-defined inner constructor with a const field" begin
        value = ConstInner(2)
        @test typeof(value) === ConstInner{Int}
        @test (value.token, value.value) === (:key, 2)
        @test_throws MethodError ConstInner(:key, 2)
    end

    @testset "Converting positional constructors with const fields" begin
        value = ConstConverts(:key, 2.0)
        @test typeof(value) === ConstConverts
        @test (value.token, value.value) === (:key, 2)

        explicit = ParametricConstConverts{Int}(:key, 2.0)
        @test typeof(explicit) === ParametricConstConverts{Int}
        @test (explicit.token, explicit.value) === (:key, 2)
    end

    @testset "Default inference for nested field types" begin
        inferred = NestedConst(:key, [1])
        explicit = NestedConst{Int}(:key, [1])
        @test typeof(inferred) === typeof(explicit) === NestedConst{Int}
        @test (inferred.token, inferred.value) == (explicit.token, explicit.value) == (:key, [1])
    end

    @testset "Macro-generated inner constructor with a const field" begin
        value = ConstMacroInner(2)
        @test typeof(value) === ConstMacroInner{Int}
        @test (value.token, value.value) === (:key, 2)

        inferred = ConstMacroInferred(2)
        @test typeof(inferred) === ConstMacroInferred{Int}
        @test (inferred.token, inferred.value) === (:key, 2)
        @test length(methods(ConstMacroInferred)) == 1
        @test_throws MethodError ConstMacroInferred(:key, 2)
    end

    @testset "User constructors keep validation with inferred fields" begin
        typed = CheckedTypedConst(:ok, 1)
        @test typeof(typed) === CheckedTypedConst{Int}
        @test (typed.token, typed.payload) === (:ok, 1)
        @test_throws ArgumentError CheckedTypedConst(:bad, 1)
        @test_throws ArgumentError CheckedTypedConst(token = :bad)
        @test_throws MethodError CheckedTypedConst(:bad)

        bare = CheckedBareConst{true}(:ok, 1.5)
        @test typeof(bare) === CheckedBareConst{true, Float64}
        @test (bare.token, bare.payload) === (:ok, 1.5)
        @test_throws ArgumentError CheckedBareConst{true}(:bad, 1)
        @test_throws MethodError CheckedBareConst{true}(:bad)
    end

    @testset "Computed field types use Julia's constructor semantics" begin
        @test computed_field_type_calls[] == native_field_type_calls
        @test fieldtype(ComputedConst, :value) === fieldtype(NativeComputedConst, :value) === Any
        if applicable(NativeComputedConst, :key, :value)
            value = ComputedConst(:key, :value)
            @test (value.token, value.value) === (:key, :value)
        else
            @test_throws MethodError ComputedConst(:key, :value)
        end
    end
end
