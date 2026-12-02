using DecisionProgramming, JuMP, Gurobi

function run_rdp(problem::Symbol, instance)
    problem in (:oil, :turbine) ||
        error("Problema desconhecido: $problem")

    # Dados da instância já gerados antes desta medição.
        total_start = time_ns()
        
            preparation_start = time_ns()
                diagram = problem == :oil ?
        build_oil_diagram(instance) :
                build_turbine_diagram(instance)
                    preparation_s = (time_ns() - preparation_start) / 1e9

    construction_start = time_ns()
    model, z, y = generate_model(
        diagram;
        model_type = "RDP",
                names = false,
                        probability_cut = false,
                                positive_path_utility = true
    )

    isnothing(constraint_by_name(model, "probability_cut")) ||
        error("probability_cut=false não foi respeitado.")
        
            set_optimizer(model, optimizer_with_attributes(
                    Gurobi.Optimizer,
                            "OptimalityTol" => 1e-9,
                                    "MIPGap" => 0
    ))
    set_time_limit_sec(model, 3600.0)
        construction_s = (time_ns() - construction_start) / 1e9

    optimize!(model)
        total_s = (time_ns() - total_start) / 1e9

    return (
        status = string(termination_status(model)),
                preparation_s = preparation_s,
                        construction_s = construction_s,
                                solver_s = solve_time(model),
                                        total_s = total_s,
        shifted_objective = has_values(model) ?
                    objective_value(model) : NaN,
        scaler = instance.scaler,
                translation = diagram.translation,
                        model = model,
        diagram = diagram,
        y = y
    )
end
