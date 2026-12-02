function validate_rdp(result, problem::Symbol, a)
    has_values(result.model) ||
        error("O modelo não tem solução disponível.")
        
            names = String.(collect(keys(result.diagram.O)))
                mass = 0.0

    for (segment, variable) in result.y
            weight = value(variable)
                    abs(weight) < 1e-9 && continue
                    
                            state = Dict(zip(names, Int.(segment)))
                            
                                    if problem == :oil
            probability = 0.0

            for o in 1:a.No_states, s in 1:a.No_states
                p = a.O[o] * a.S[o, s]

                for i in 1:a.No_tests
                    p *= a.T[
                        i, state["T$i"], s, state["Tr$i"]
                                            ]
                                                            end

                probability += p
            end

        elseif problem == :turbine
                    se, te = state["SE"], state["TE"]
                                id, sr, tr = state["ID"], state["SR"], state["TR"]
                                
                                            probability = sum(
                a.PSH[h] * a.PSS[h, ss] * a.PTS[h, ts] *
                a.PSE[ss, ts, se] * a.PTE[ts, te] *
                a.PSR[se, ss, id, sr] *
                a.PTR[te, ts, sr, id, tr]
                for h in 1:a.No_states,
                                    ss in 1:a.No_states,
                    ts in 1:a.No_states
                                )
                                        else
            error("Problema desconhecido: $problem")
                    end

        mass += weight * probability
            end

    valid_mass = isapprox(mass, 1.0; atol=1e-5, rtol=1e-6)
    
        ev = result.shifted_objective -
                 (result.scaler + result.translation) * mass

    return (
            probability_mass = mass,
                    valid_mass = valid_mass,
                            optimal = result.status == "OPTIMAL",
                                    ev = ev
    )
end
