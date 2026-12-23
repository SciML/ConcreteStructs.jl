# ConcreteStructs.jl
![](assets/ConcreteStructs_logo.png)

| **Documentation**                                                               | **Build Status**                                                                                |
|:-------------------------------------------------------------------------------:|:-----------------------------------------------------------------------------------------------:|
| [![][docs-stable-img]][docs-stable-url] [![][docs-dev-img]][docs-dev-url] | [![][github-img]][github-url] [![][codecov-img]][codecov-url] |


[docs-dev-img]: https://img.shields.io/badge/docs-latest-blue.svg
[docs-dev-url]: https://SciML.github.io/ConcreteStructs.jl/dev

[docs-stable-img]: https://img.shields.io/badge/docs-stable-blue.svg
[docs-stable-url]: https://SciML.github.io/ConcreteStructs.jl/stable

[github-img]: https://img.shields.io/github/workflow/status/SciML/ConcreteStructs.jl/CI
[github-url]: https://github.com/SciML/ConcreteStructs.jl/actions/workflows/CI

[codecov-img]: https://img.shields.io/codecov/c/github/SciML/ConcreteStructs.jl
[codecov-url]: https://codecov.io/gh/SciML/ConcreteStructs.jl


ConcreteStructs.jl exports the macro `@concrete`, which can be used to make non-concrete structs
concrete without the boilerplate of adding type parameters.

```julia
using ConcreteStructs

@concrete struct AB
    a
    b
end
```
```julia-repl
julia> ab = AB("hi", 1+im)
AB{String,Complex{Int64}}("hi", 1 + 1im)
```
 The macro also supports the `terse` keyword to allow the types to show without their parameters while in `:compact => true` mode of an `IOContext`.
```julia
@concrete terse mutable struct CDE{D} <: Number
    d::D
    c
    e::Symbol
end
```
```julia-repl
julia> cde = CDE(1f0, (1,2.0), :yo)
CDE(1.0f0, (1, 2.0), :yo)

julia> typeof(cde)
CDE{Float32,Tuple{Int64,Float64}}
```
Types with more complicated parameterizations are also handled
```julia
@concrete terse struct FGH{T,N,G<:AbstractArray{T,N}} <: AbstractArray{T,N}
    g::G
    h::T
    f
    function FGH(g::AbstractArray{T,N}, h::H, f) where {T,N,H}
        Tnew = promote_type(T, H)
        g, h = Tnew.(g), Tnew(h)
        return new{Tnew,N,typeof(g),typeof(f)}(g, h, f)
    end
end

Base.size(x::FGH) = size(x.g)

Base.getindex(x::FGH, i...) = getindex(x.g[i...])
```
```julia-repl
julia> fgh = FGH([1,2,3], 4, nothing)
3-element FGH:
 1
 2
 3

julia> typeof(fgh)
FGH{Int64,1,Array{Int64,1},Nothing}
```

In a mutable struct containing only field declarations, a bare `const` field adds a type
parameter when `@concrete` also infers a parameter for another field. If Julia supplies the
constructor, or the body contains a macro or an inner constructor, the bare `const` field
keeps its original declaration.

```julia
@concrete mutable struct Generated
    const token
    value
end

@concrete mutable struct WithInner{T}
    const token
    value::T
    WithInner(value::T) where {T} = new{T}(:key, value)
end
```

## Attributions
<div>Icon modified from <a href="https://www.flaticon.com/free-icon/building_2139469?term=concrete+building&related_id=2139469&origin=search">Building icon</a> made by <a href="https://www.flaticon.com/authors/skyclick" title="Skyclick">Skyclick</a> from <a href="https://www.flaticon.com/" title="Flaticon">www.flaticon.com</a></div>
