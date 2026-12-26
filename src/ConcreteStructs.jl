"""
    ConcreteStructs

ConcreteStructs exports the macro `@concrete`, which can be used to concretely parameterize
structs.
"""
module ConcreteStructs


export @concrete


"""
    @concrete struct
    @concrete mutable struct
    @concrete terse struct
    @concrete terse mutable struct

The `@concrete` macro makes non-concrete structs concrete, saving the boilerplate of making
type parameters. The `terse` keyword causes the types to show without their parameters while
in `:compact => true` mode of an `IOContext`.

## Examples
```jldoctest
julia> using ConcreteStructs

julia> @concrete struct AB
           a
           b
       end

julia> ab = AB("hi", 1 + im)
AB{String, Complex{Int64}}("hi", 1 + 1im)

julia> @concrete terse mutable struct CDE{D} <: Number
           d::D
           c
           e::Symbol
       end

julia> cde = CDE(1.0f0, (1, 2.0), :yo)
CDE{Float32}(1.0f0, (1, 2.0), :yo)

julia> typeof(cde)
CDE{Float32,Tuple{Int64, Float64}}

julia> @concrete terse struct FGH{T, N, G <: AbstractArray{T, N}} <: AbstractArray{T, N}
           f
           g::G
           h::T
       end

julia> Base.size(x::FGH) = size(x.g);

julia> Base.getindex(x::FGH, i...) = getindex(x.g[i...]);

julia> fgh = FGH(nothing, [1, 2, 3], 4)
3-element FGH{Int64,1,Vector{Int64}}:
 1
 2
 3

julia> typeof(fgh)
FGH{Int64,1,Vector{Int64},Nothing}
```
"""
macro concrete(expr)
    expr, _, _ = _concretize(expr)
    return esc(expr)
end

macro concrete(terse, expr)
    terse isa Symbol && terse == :terse || error("Invalid usage of @concrete")

    expr, struct_name, type_params = _concretize(expr)
    struct_name = string(struct_name)
    num_params = length(type_params)

    terse_string = if num_params == 0
        struct_name
    else
        :($(struct_name) * "{" * join(T.parameters[1:$num_params], ",") * "}")
    end

    return quote
        $(Base).@__doc__ $expr
        function Base.show(io::IO, T::Type{<:$(Symbol(struct_name))})
            return if T isa UnionAll
                print(io, $struct_name)
            else
                print(io, $(struct_name) * "{" * join(T.parameters[1:$num_params], ",") * "}")
            end
        end
        function Base.show(io::IO, ::MIME"text/plain", T::Type{<:$(Symbol(struct_name))})
            if T isa UnionAll
                return print(io, $struct_name)
            else
                return print(io, $(struct_name) * "{" * join(T.parameters, ",") * "}")
            end
        end
    end |> esc
end


# Parse whole struct definition for the @concrete macro
function _concretize(expr)
    original_expr, expr = _find_struct_def(expr)

    is_mutable = expr.args[1]
    struct_name, type_params, super = _parse_head(expr.args[2])
    body_lines = expr.args[3].args
    concretize_const = !any(_is_const_field, body_lines) ||
        !any(_is_inner_constructor, body_lines)
    line_tuples = if concretize_const
        _parse_line.(body_lines)
    else
        map(line -> _is_const_field(line) ? (line, nothing) : _parse_line(line), body_lines)
    end
    lines = first.(line_tuples)
    type_params_full = (type_params..., filter(x -> x !== nothing, last.(line_tuples))...)

    struct_type = if length(type_params_full) == 0
        struct_name
    else
        Expr(:curly, struct_name, type_params_full...)
    end

    head = Expr(:(<:), struct_type, super)
    constructor_expr = _make_constructor(
        struct_name, type_params, type_params_full, lines, concretize_const
    )
    body = Expr(:block, lines..., constructor_expr)
    struct_expr = Expr(:struct, is_mutable, head, body)

    struct_expr = _apply_original_expr(original_expr, struct_expr)

    return struct_expr, struct_name, type_params
end


_is_const_field(line) = line isa Expr && line.head === :const

# These macros keep or choose an expression already present in the body.
const _TRANSPARENT_BODY_MACROS = (
    Symbol("@__doc__"),
    Symbol("@assume_effects"),
    Symbol("@constprop"),
    Symbol("@doc"),
    Symbol("@generated"),
    Symbol("@inline"),
    Symbol("@noinline"),
    Symbol("@nospecialize"),
    Symbol("@propagate_inbounds"),
    Symbol("@pure"),
    Symbol("@static"),
)

# Any method definition in a struct body suppresses Julia's default constructors
# and can call `new`, regardless of how the receiver or `where` bounds are spelled.
function _is_inner_constructor(line)
    line isa Expr || return false
    if line.head === :block || line.head === :global || line.head === :local
        return any(_is_inner_constructor, line.args)
    elseif line.head === :if || line.head === :elseif || line.head === :(&&) || line.head === :(||)
        for i in 2:length(line.args)
            _is_inner_constructor(line.args[i]) && return true
        end
        return false
    elseif line.head === :macrocall
        return _macrocall_is_inner_constructor(line)
    elseif line.head === :function
        return true
    elseif line.head === :(=)
        signature = line.args[1]
        while signature isa Expr && (signature.head === :where || signature.head === :(::))
            signature = signature.args[1]
        end
        return signature isa Expr && signature.head === :call
    end
    return false
end

function _macro_basename(annotation)
    if annotation isa GlobalRef
        return annotation.name
    elseif annotation isa QuoteNode
        value = annotation.value
        return value isa Symbol ? value : nothing
    elseif annotation isa Expr && annotation.head === :. && length(annotation.args) == 2
        return _macro_basename(annotation.args[2])
    else
        return annotation isa Symbol ? annotation : nothing
    end
end

function _macrocall_is_inner_constructor(line)
    args = line.args
    for i in 2:length(args)
        _is_inner_constructor(args[i]) && return true
    end
    # A macro can expand to a constructor that is not spelled in its arguments.
    name = _macro_basename(args[1])
    return name === nothing || !(name in _TRANSPARENT_BODY_MACROS)
end


_without_default(line) = line isa Expr && line.head === :(=) ? line.args[1] : line

# Make the inner constructor functions
function _make_constructor(struct_name, type_params, type_params_full, lines, concretize_const)
    user_lines = lines
    lines = if concretize_const
        map(line -> _without_default(_is_const_field(line) ? line.args[1] : line), lines)
    else
        map(_without_default, lines)
    end
    field_lines = filter(line -> ((line isa Expr) && (line.head === :(::))), lines)
    args = map(x -> x.args, field_lines)
    vars = first.(args)
    var_types = last.(args)

    if length(type_params) == length(type_params_full) && all(type_params .== type_params_full)
        return Expr(:block)
    end

    new_params = _strip_super(type_params_full)
    constructors = Any[]
    if !_has_constructor(user_lines, struct_name, length(new_params), length(vars))
        push!(
            constructors, :(
                function $struct_name{$(new_params...)}($(vars...)) where {$(type_params_full...)}
                    return new{$(new_params...)}($(vars...))
                end
            )
        )
    end
    all_params = _strip_super(type_params)
    inferred = _inferable_params.(var_types)
    inferred_types = [
        _binding_type(t, setdiff(all_params, reduce(vcat, (inferred[j] for j in eachindex(inferred) if j != i); init = Any[]))) for
            (i, t) in enumerate(var_types)
    ]
    constructor_params = _get_constructor_params(type_params, type_params_full, inferred_types)
    partial_params = _get_partial_params(type_params, var_types)
    for params in unique([constructor_params, partial_params])
        _has_constructor(user_lines, struct_name, length(params), length(vars)) && continue
        callee = isempty(params) ? struct_name : :($struct_name{$(params...)})
        types = params == constructor_params ? inferred_types : var_types
        typed_fields = [:($v::$t) for (v, t) in zip(vars, types)]
        push!(
            constructors, :(
                function $callee($(typed_fields...), extra...) where {$(type_params_full...)}
                    isempty(extra) || throw(MethodError($struct_name, tuple($(vars...), extra...)))
                    return new{$(new_params...)}($(vars...))
                end
            )
        )
    end
    return Expr(:block, constructors...)
end


function _has_constructor(lines, name, nparams, nargs)
    for line in lines
        line isa Expr || continue
        if line.head === :macrocall || line.head === :block
            _has_constructor(line.args[2:end], name, nparams, nargs) && return true
            continue
        end
        line.head in (:(=), :function) || continue
        sig = line.args[1]
        while sig isa Expr && sig.head === :where
            sig = sig.args[1]
        end
        sig isa Expr && sig.head === :call || continue
        callee = sig.args[1]
        ncallee = if callee === name
            0
        elseif callee isa Expr && callee.head === :curly && callee.args[1] === name
            length(callee.args) - 1
        else
            continue
        end
        positional_args = filter(arg -> !(arg isa Expr && arg.head === :parameters), sig.args[2:end])
        while !isempty(positional_args) && last(positional_args) isa Expr &&
                last(positional_args).head in (:(=), :kw)
            pop!(positional_args)
        end
        ncallee == nparams && length(positional_args) == nargs &&
            all(arg -> arg isa Symbol, positional_args) && return true
    end
    return false
end

function _binding_type(t, params)
    if t isa Expr && t.head === :curly && t.args[1] === :Union
        needed = intersect(params, _strip_super(t))
        arms = filter(arm -> isempty(setdiff(needed, _strip_super([arm]))), t.args[2:end])
        isempty(arms) && return t
        return length(arms) == 1 ? only(arms) : Expr(:curly, :Union, arms...)
    end
    return t
end


# Get the parameters that are unmatched to variables and need to be annotated in the constructor
function _get_constructor_params(type_params, type_params_full, var_types)
    subparams = _get_subparams(type_params_full)
    type_params = _strip_super(type_params)
    var_types = [subparams; vcat(_inferable_params.(var_types)...)]
    return setdiff(type_params, var_types)
end


function _inferable_params(t)
    if t isa Expr && t.head === :curly && t.args[1] === :Union
        arms = _inferable_params.(t.args[2:end])
        return isempty(arms) ? [] : reduce(intersect, arms)
    end
    return _strip_super([t])
end


# Get the parameters that no field type or parameter bound names at its top level
function _get_partial_params(type_params, var_types)
    subparams = _get_subparams(type_params)
    return setdiff(_strip_super(type_params), [subparams; var_types])
end


# Strip supertype annotations
_strip_super(x) = x
_strip_super(x::Union{Tuple, AbstractVector}) = vcat(_strip_super.(x)...)
function _strip_super(x::Expr)
    if x.head == :(<:)
        return x.args[1]
    elseif x.head == :curly
        return vcat((_strip_super(y) for y in x.args[2:end])...)
    else
        return x
    end
end


# Get the subparameters of supertypes of subtype parameters (sorry)
_get_subparams(x) = []
_get_subparams(x::Union{Tuple, AbstractVector}) = vcat(_get_subparams.(x)...)
function _get_subparams(x::Expr)
    if x.head === :curly
        return x.args[2:end]
    elseif x.head === :(<:)
        return _get_subparams(x.args[2:end])
    end
end


# Parse the top line of the struct definition
_parse_head(head::Symbol) = (_parse_struct_def(head)..., :(Any))
function _parse_head(head::Expr)
    if head.head === :curly
        super = :(Any)
        struct_name, type_params = _parse_struct_def(head)
    elseif head.head === :(<:)
        super = head.args[2]
        struct_name, type_params = _parse_head(head.args[1])
    else
        error("Invalid usage of @concrete.")
    end

    return (struct_name, type_params, super)
end


# Parse the struct name and parameters
_parse_struct_def(struct_def::Symbol) = (struct_def, [])
_parse_struct_def(struct_def::Expr) = (struct_def.args[1], struct_def.args[2:end])


# Parse a line of the body of the struct def. Returns the line and the type parameter to be
# included in the struct header
_parse_line(line) = (line, nothing)
function _parse_line(line::Expr)
    if line.head === :const
        out = _parse_line(line.args[1])
        return (Expr(:const, out[1]), out[2])
    end
    assignment = line.head === :(=)
    annotation = nothing
    val = nothing
    if assignment
        val = line.args[2]
        line, annotation = _parse_line(line.args[1])
    end

    out = if line isa Expr && line.head === :(<:)
        field = line.args[1]
        T = line.args[2]
        sym = Symbol(:__T_, field)
        (:($field::$sym), :($sym <: $T))
    else
        (line, annotation)
    end

    return if assignment
        (:($(out[1]) = $val), out[2])
    else
        out
    end


    # if (T isa Symbol && isdefined(Base.Main, T) && !isconcretetype(Base.eval(Base.Main, T))) || T isa Expr
    #     sym = Symbol("__T_" * string(field))
    #     return (:($field::$sym), :($sym<:$T))
    # else
    #     return (line, nothing)
    # end
end
function _parse_line(line::Symbol)
    T = Symbol("__T_" * string(line))
    return (:($line::$T), T)
end

# find the struct def in case its encapsuled in other macros
# returns full_original_expression, struct_definition_expr
function _find_struct_def(expr; tl_expr = expr)
    if expr.head == :struct
        return tl_expr, expr
    elseif expr.head == :macrocall
        return _find_struct_def(expr.args[3]; tl_expr = tl_expr)
    end
    return error("Invalid usage of @concrete.")
end

# finds where the struct is defined in original_expr and plugs in struct_expr
function _apply_original_expr(original_expr, struct_expr)
    if original_expr.head == :struct
        original_expr.args = struct_expr.args
    elseif original_expr.head == :macrocall
        original_expr.args[3] = _apply_original_expr(original_expr.args[3], struct_expr)
    else
        error("Unsupported expression.")
    end
    return original_expr
end

using PrecompileTools: @compile_workload, @setup_workload

@setup_workload begin
    @compile_workload begin
        expression = quote
            @concrete struct PrecompileExample
                value
            end
        end
        macroexpand(@__MODULE__, expression)
    end
end

end
