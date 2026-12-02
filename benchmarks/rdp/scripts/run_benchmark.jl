using TOML, Dates, SHA, JuMP, Gurobi

const ROOT = dirname(@__DIR__)

include(joinpath(@__DIR__, "benchmark_instances.jl"))
using .BenchmarkInstances

include(joinpath(@__DIR__, "run_rdp.jl"))
include(joinpath(@__DIR__, "validate_rdp.jl"))
include(joinpath(@__DIR__, "run_newdp.jl"))

file_hash(path) = bytes2hex(sha256(read(path)))

function csv_row(io, values)
    fields = map(values) do value
        "\"" * replace(string(value), "\"" => "\"\"") * "\""
    end
    println(io, join(fields, ","))
    flush(io)
end

function execute_method(method, problem, instance)
    validation = nothing

    elapsed = @elapsed begin
        result = method == "RDP" ?
            run_rdp(problem, instance) :
            NewDPBenchmark.run_newdp(problem, instance)
    end

    if method == "RDP"
        validation = validate_rdp(result, problem, instance)
        ev = validation.ev
        valid = validation.optimal && validation.valid_mass
        mass = validation.probability_mass
    else
        ev = result.ev
        valid = result.status == "OPTIMAL" && result.has_solution
        mass = ""
    end

    return (
        status = result.status,
        valid = valid,
        ev = ev,
        mass = mass,
        wall_s = elapsed,
        internal_total_s = result.total_s,
        preparation_s = result.preparation_s,
        construction_s = result.construction_s,
        solver_s = result.solver_s
    )
end

function main()
    experiment_file = joinpath(ROOT, "experiment.toml")
    experiment = TOML.parsefile(experiment_file)
    settings = experiment["benchmark"]

    instances_file = joinpath(ROOT, settings["instances_file"])
    instances = TOML.parsefile(instances_file)

    # Confere o commit instalado no ambiente ativo.
    manifest_file = joinpath(ROOT, "Manifest.toml")
    manifest = TOML.parsefile(manifest_file)
    package = only(manifest["deps"]["DecisionProgramming"])

    get(package, "repo-rev", "") == experiment["rdp"]["commit"] ||
        error("O commit instalado do RDP difere de experiment.toml.")

    NewDPBenchmark.COMMIT == experiment["newdp"]["commit"] ||
        error("O commit do carregador New DP difere de experiment.toml.")

    repetitions = settings["repetitions"]
    repetitions >= 1 || error("repetitions deve ser pelo menos 1.")

    # Cada execução recebe uma pasta nova.
    run_id = Dates.format(now(), "yyyymmdd_HHMMSS_sss")
    output = joinpath(
        ROOT, "results",
        experiment["rdp"]["commit"][1:12],
        run_id
    )
    ispath(output) && error("A pasta da rodada já existe.")
    mkpath(output)

    # Guarda os arquivos efetivamente usados nesta rodada.
    snapshot = joinpath(output, "snapshot")
    mkpath(snapshot)

    for name in ("Project.toml", "Manifest.toml", "experiment.toml")
        cp(joinpath(ROOT, name), joinpath(snapshot, name))
    end
    cp(instances_file, joinpath(snapshot, "instances.toml"))
    cp(@__DIR__, joinpath(snapshot, "scripts"))

    metadata = Dict(
        "run_id" => run_id,
        "started_at" => string(now()),
        "julia_version" => string(VERSION),
        "os" => string(Sys.KERNEL),
        "cpu" => first(Sys.cpu_info()).model,
        "logical_cpu_count" => Sys.CPU_THREADS,
        "julia_threads" => Threads.nthreads(),
        "rdp_commit" => experiment["rdp"]["commit"],
        "newdp_commit" => experiment["newdp"]["commit"],
        "manifest_sha256" => file_hash(manifest_file),
        "instances_sha256" => file_hash(instances_file),
        "warmup" => settings["warmup"],
        "repetitions" => repetitions,
        "timing_policy" =>
            "Wall time da chamada de cada formulação; geração da instância e validação excluídas."
    )

    open(joinpath(output, "metadata.toml"), "w") do io
        TOML.print(io, metadata)
    end

    println("Resultados: ", output)

    open(joinpath(output, "results.csv"), "w") do results_io
        open(joinpath(output, "validation.csv"), "w") do validation_io
            csv_row(results_io, (
                "Problem", "Size", "Instance", "Seed", "Repetition",
                "Method", "Status", "EV", "ProbabilityMass",
                "WallTime_s", "InternalTotal_s", "Preparation_s",
                "Construction_s", "Solver_s", "Error"
            ))

            csv_row(validation_io, (
                "Problem", "Size", "Instance", "Seed",
                "Repetition", "RDP_EV", "NewDP_EV", "PASS"
            ))

            for problem in (:oil, :turbine)
                configuration = instances[string(problem)]
                size = configuration[
                    problem == :oil ? "num_tests" : "num_states"
                ]
                seeds = configuration["seeds"]

                build(seed) = problem == :oil ?
                    build_oil_instance(size, seed) :
                    build_turbine_instance(size, seed)

                if settings["warmup"]
                    println("Aquecimento: ", problem)
                    warmup_instance = build(first(seeds))

                    for method in ("RDP", "NewDP")
                        warmup = execute_method(
                            method, problem, warmup_instance
                        )
                        warmup.valid ||
                            error("Aquecimento inválido: $problem / $method")
                    end
                end

                for (index, seed) in enumerate(seeds)
                    instance = build(seed)

                    for repetition in 1:repetitions
                        pair = Dict{String,Any}()

                        # Alterna a ordem entre instâncias/repetições.
                        methods = isodd(index + repetition) ?
                            ("RDP", "NewDP") : ("NewDP", "RDP")

                        for method in methods
                            println(
                                problem, " | instância ", index,
                                " | repetição ", repetition,
                                " | ", method
                            )

                            try
                                result = execute_method(
                                    method, problem, instance
                                )
                                pair[method] = result

                                csv_row(results_io, (
                                    problem, size, index, seed, repetition,
                                    method, result.status, result.ev,
                                    result.mass, result.wall_s,
                                    result.internal_total_s,
                                    result.preparation_s,
                                    result.construction_s,
                                    result.solver_s, ""
                                ))
                            catch exception
                                message = sprint(showerror, exception)

                                csv_row(results_io, (
                                    problem, size, index, seed, repetition,
                                    method, "ERROR", "", "", "", "", "",
                                    "", "", message
                                ))
                                rethrow()
                            end
                        end

                        rdp = pair["RDP"]
                        newdp = pair["NewDP"]

                        passed = rdp.valid && newdp.valid &&
                            isapprox(
                                rdp.ev, newdp.ev;
                                atol=settings["ev_atol"],
                                rtol=settings["ev_rtol"]
                            )

                        csv_row(validation_io, (
                            problem, size, index, seed, repetition,
                            rdp.ev, newdp.ev, passed
                        ))

                        passed || error(
                            "Comparação não passou: $problem, instância $index. Resultados preservados em $output"
                        )
                    end
                end
            end
        end
    end

    write(
        joinpath(output, "VALIDATED.txt"),
        "PASS: status ótimo e EVs equivalentes em todas as comparações; massa RDP válida."
    )

    println("Rodada concluída e validada: ", output)
end

main()