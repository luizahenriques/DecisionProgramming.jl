module NewDPBenchmark
    using JuMP, Gurobi, DataStructures, Statistics, Random
        using Base.Iterators: product

    const COMMIT = "ac41d5199e335f27f7c62fc90d440c82003b4f8c"
    
        module Oil
        using JuMP, Gurobi, DataStructures, Statistics, Random
                using Base.Iterators: product
    end

    module Turbine
        using JuMP, Gurobi, DataStructures, Statistics, Random
        using Base.Iterators: product
    end

    function load_model!(target, relative_path)
        path = joinpath(@__DIR__, "newdp", COMMIT, relative_path...)
                source = read(path, String)
                
                        original_return =
                                    "return (dt2, dt1, dt8,dt5, solve_time(model2), objective_value(model2))"
                                    
                                            count(original_return, source) == 1 ||
            error("Formato inesperado no código do Topias: $path")
            
                    extended_return = "return (dt2, dt1, dt8, dt5, solve_time(model2), has_values(model2) ? objective_value(model2) : NaN, string(termination_status(model2)), has_values(model2))"
                    
                            source = replace(
                                        source, original_return => extended_return
                                                )
                                                
                                                        start = findfirst("function DP_model(", source)
                                                                isnothing(start) && error("DP_model não encontrada: $path")

        expression, _ = Meta.parse(
                    source, first(start); raise=true
                            )
                            
                                    expression isa Expr && expression.head == :function ||
            error("Não foi encontrada uma definição de função.")
            
                    Core.eval(target, expression)
                        end

    load_model!(Oil, ("oil", "test_oil_DP.jl"))
        load_model!(Turbine, ("turbine", "test_turbine_example_DP.jl"))
        
            function run_newdp(problem::Symbol, a)
        n = a.No_states
        
                if problem == :oil
            result = Base.invokelatest(
                            Oil.DP_model,
                                            1:n, 1:n, 1:2,
                n, a.No_tests, Float64(a.scaler),
                a.O, a.S, a.T, a.V, a.U
            )

        elseif problem == :turbine
                    data = (
                SH=1:n, SSS=1:n, STS=1:n, STF=1:n,
                PSH=a.PSH, PSS=a.PSS, PTS=a.PTS,
                PSE=a.PSE, PTE=a.PTE,
                PSR=a.PSR, PTR=a.PTR, PTF=a.PTF, U=a.U
            )

            for (name, value) in pairs(data)
                Core.eval(Turbine, Expr(:(=), name, value))
            end

            result = Base.invokelatest(
                            Turbine.DP_model,
                                            1:n, 1:n, 1:2,
                1:(n+1), 1:(n+1), 1:3, n
            )
        else
            error("Problema desconhecido: $problem")
        end

        return (
                    preparation_s = result[1],
                                construction_s = result[2],
                                            total_s = result[3],
                                                        solver_s = result[5],
                                                                    shifted_objective = result[6],
                                                                                status = result[7],
                                                                                            has_solution = result[8],
                                                                                                        ev = result[6] - a.scaler
                                                                                                                )
                                                                                                                    end
end
