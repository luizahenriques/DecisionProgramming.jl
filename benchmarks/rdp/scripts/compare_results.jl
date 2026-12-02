# Julia 1.11; somente bibliotecas padrao. Nao executa otimizacoes.
# Salve em RDPBenchmarks/scripts/compare_results.jl
# Uso: julia --project=. scripts/compare_results.jl
# Opcional: --root="G:/.../RDPBenchmarks" --metric=Construction_s
using TOML, DelimitedFiles, Statistics, Printf, Dates, SHA

# Display labels for retained commits; rejected commits are tracked separately.
const HISTORICAL_VERSIONS = Dict(
    "5f5ab64edcabfb31e243b1b5aa87289e5e7c9ffc" => "V1",
    "b7fb6a1a5229c00cf06b99b9dd72cd9636fc6e91" => "V2",
    "0daefc7091e22b2a9f9e87bea7f90b4baa4af5d4" => "V3"
)
const EXCLUDED_COMMITS = Set([
    "c1cfbae3c0262f2f0cffa5e286ab576aa9fd8e27",
    "6949e2737ceaa5df99af3c3a9f6c083176c3f1f7"
])

function options(args)
    cfg = Dict("root" => dirname(@__DIR__), "metric" => "WallTime_s")
    for arg in args
        startswith(arg, "--") || error("Use --chave=valor: $arg")
        p = split(arg[3:end], '='; limit=2)
        length(p) == 2 && haskey(cfg, p[1]) || error("Opcao desconhecida: $arg")
        cfg[p[1]] = p[2]
    end
    cfg["metric"] in ("WallTime_s", "Construction_s", "Preparation_s", "Solver_s", "InternalTotal_s") || error("Metrica desconhecida")
    cfg["root"] = abspath(cfg["root"])
    cfg
end

function read_csv(path)
    isfile(path) || error("Arquivo ausente: $path")
    data, head = readdlm(path, ',', Any; header=true, quotes=true)
    names = replace.(strip.(string.(vec(head))), '\ufeff' => "")
    length(unique(names)) == length(names) || error("Cabecalho duplicado: $path")
    [Dict(names[j] => string(data[i,j]) for j in eachindex(names)) for i in axes(data,1)]
end
number(row, key) = parse(Float64, row[key])
integer(row, key) = Int(number(row, key))
instance_key(r) = (integer(r,"Size"), integer(r,"Instance"), integer(r,"Seed"))
pair_key(r) = (r["Problem"], instance_key(r)..., integer(r,"Repetition"))
file_hash(path) = bytes2hex(sha256(read(path)))

function discover(root)
    results = joinpath(root, "results")
    isdir(results) || error("Pasta de resultados ausente: $results")
    grouped = Dict{String,Vector{Any}}()
    for folder in sort(readdir(results; join=true))
        isdir(folder) || continue
        for run in sort(readdir(folder; join=true))
            isdir(run) || continue
            if !isfile(joinpath(run,"VALIDATED.txt"))
                println("Ignorada (sem VALIDATED.txt): ", run)
                continue
            end
            meta = TOML.parsefile(joinpath(run,"metadata.toml"))
            sha = meta["rdp_commit"]
            occursin(r"^[0-9a-f]{40}$", sha) || error("Commit invalido em $run")
            startswith(sha, basename(folder)) || error("Pasta e commit discordam: $run")
            push!(get!(grouped,sha,Any[]), (;path=run,meta))
        end
    end
    isempty(grouped) && error("Nenhuma rodada validada encontrada.")
    selected = Any[]
    for (sha,runs) in grouped
        sort!(runs; by=r -> (r.meta["started_at"],r.meta["run_id"]))
        last_run = last(runs)
        push!(selected,(; last_run..., first_seen=first(runs).meta["started_at"]))
        println("Selecionada ", sha[1:12], ": ", last_run.path,
                " (mais recente entre ",length(runs)," rodada(s) validada(s))")
    end
    baseline = "5f5ab64edcabfb31e243b1b5aa87289e5e7c9ffc"
    sort!(selected; by=r -> (r.meta["rdp_commit"] == baseline ? 0 : 1, r.first_seen, r.meta["rdp_commit"]))
    included = Any[]
    next_version = 3
    for run in selected
        sha = run.meta["rdp_commit"]
        if sha in EXCLUDED_COMMITS
            println("Excluida dos comparativos: ",get(HISTORICAL_VERSIONS,sha,sha[1:12])," / ", sha[1:12], " (resultados preservados)")
            continue
        end
        version = get(HISTORICAL_VERSIONS,sha,"")
        if isempty(version)
            next_version += 1
            version = "V$next_version"
        end
        push!(included,(;run...,version))
    end
    isempty(included) && error("Nenhuma versao incluida nos comparativos.")
    included
end

function inspect_run(run, metric)
    dir, meta = run.path, run.meta
    snapshot = joinpath(dir,"snapshot")
    inputs_path = joinpath(snapshot,"instances.toml")
    file_hash(inputs_path) == meta["instances_sha256"] || error("Configuracao de instancias alterada: $dir")
    file_hash(joinpath(snapshot,"Manifest.toml")) == meta["manifest_sha256"] || error("Manifest alterado: $dir")
    inputs = TOML.parsefile(inputs_path)
    rows = read_csv(joinpath(dir,"results.csv"))
    isempty(rows) && error("CSV vazio: $dir")
    expected = Set{Tuple{String,Int,Int,Int}}()
    for problem in ("oil","turbine")
        conf = inputs[problem]
        size = conf[problem == "oil" ? "num_tests" : "num_states"]
        seeds = conf["seeds"]
        length(seeds) == 10 || error("Esperadas 10 sementes de $problem: $dir")
        length(unique(seeds)) == 10 || error("Sementes duplicadas: $dir")
        for (i,seed) in enumerate(seeds)
            push!(expected,(problem,size,i,seed))
        end
    end
    repetitions = Int(meta["repetitions"])
    repetitions >= 1 || error("Repeticoes invalidas: $dir")
    seen = Set{Tuple{String,Int,Int,Int,Int,String}}()
    indexed = Dict{Tuple{String,Int,Int,Int,Int},Dict{String,Any}}()
    for row in rows
        key = pair_key(row)
        key[1:4] in expected || error("Instancia inesperada: $key em $dir")
        key[5] in 1:repetitions || error("Repeticao inesperada: $dir")
        method = row["Method"]
        method in ("RDP","NewDP") || error("Metodo desconhecido: $method")
        full_key = (key...,method)
        full_key in seen && error("Observacao duplicada: $full_key em $dir")
        push!(seen,full_key)
        row["Status"] == "OPTIMAL" || error("Status nao otimo: $full_key em $dir")
        isempty(strip(get(row,"Error",""))) || error("Erro registrado: $full_key")
        elapsed = number(row,metric)
        isfinite(elapsed) && elapsed >= 0 || error("Tempo invalido: $full_key")
        isfinite(number(row,"EV")) || error("EV invalido: $full_key")
        if method == "RDP"
            isapprox(number(row,"ProbabilityMass"),1.0;atol=1e-5,rtol=1e-6) || error("Massa RDP invalida: $full_key")
        end
        get!(indexed,key,Dict{String,Any}())[method] = row
    end
    length(seen) == length(expected)*repetitions*2 || error("Resultados incompletos: $dir")
    cfg = TOML.parsefile(joinpath(snapshot,"experiment.toml"))
    cfg["rdp"]["commit"] == meta["rdp_commit"] || error("Commit RDP inconsistente: $dir")
    cfg["newdp"]["commit"] == meta["newdp_commit"] || error("Commit New DP inconsistente: $dir")
    ev_matches = Dict{Tuple{String,Int,Int,Int},Bool}()
    for (key,pair) in indexed
        length(pair)==2 || error("Par incompleto: $key")
        matches = isapprox(number(pair["RDP"],"EV"),number(pair["NewDP"],"EV");
                 atol=cfg["benchmark"]["ev_atol"],rtol=cfg["benchmark"]["ev_rtol"])
        ev_matches[key[1:4]] = get(ev_matches,key[1:4],true) && matches
        matches || error("EVs divergentes: $key")
    end
    validations = read_csv(joinpath(dir,"validation.csv"))
    validation_keys = Set{Tuple{String,Int,Int,Int,Int}}()
    for row in validations
        key = pair_key(row)
        key in validation_keys && error("Validacao duplicada: $dir")
        push!(validation_keys,key)
        lowercase(row["PASS"]) == "true" || error("Validacao nao aprovada: $dir")
    end
    validation_keys == Set(keys(indexed)) || error("Validacoes incompletas: $dir")
    means = Dict{Tuple{String,String},Float64}()
    for problem in ("oil","turbine"), method in ("RDP","NewDP")
        # Media de repeticoes dentro de cada instancia; depois media das 10 instancias.
        values_by_instance = Dict{Tuple{Int,Int,Int},Vector{Float64}}()
        for row in rows
            row["Problem"] == problem && row["Method"] == method || continue
            push!(get!(values_by_instance,instance_key(row),Float64[]),number(row,metric))
        end
        means[(problem,method)] = mean(mean(v) for v in values(values_by_instance))
    end
    ev_counts = Dict(problem => (
        matched = count(kv -> first(kv)[1] == problem && last(kv), ev_matches),
        total = count(key -> key[1] == problem, keys(ev_matches))
    ) for problem in ("oil","turbine"))
    (; run..., means, ev_counts,
        ev_atol=cfg["benchmark"]["ev_atol"], ev_rtol=cfg["benchmark"]["ev_rtol"],
        cohort=expected, generator_hash=file_hash(joinpath(snapshot,"scripts","benchmark_instances.jl")))
end

escape_xml(s) = replace(string(s), '&'=>"&amp;", '<'=>"&lt;", '>'=>"&gt;", '"'=>"&quot;")
fmt(x) = @sprintf("%.4g", x)
function chart(path, runs, problem, metric)
    count_versions=length(runs)
    width=max(850,200*count_versions+180); height=605
    left=100; right=width-55; top=95; bottom=405
    ymax=maximum(r.means[(problem,m)] for r in runs for m in ("RDP","NewDP"))
    ymax=ymax==0 ? 1.0 : 1.22*ymax
    x(i)=count_versions==1 ? (left+right)/2 : left+(i-1)*(right-left)/(count_versions-1)
    y(v)=bottom-v/ymax*(bottom-top)
    title=problem=="oil" ? "Oil Wildcatter — 3 testes" : "Turbine — 3 estados"
    open(path,"w") do io
        println(io,"<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"$width\" height=\"$height\" viewBox=\"0 0 $width $height\">")
        println(io,"<rect width=\"100%\" height=\"100%\" fill=\"white\"/><g font-family=\"Arial, sans-serif\" fill=\"#172033\">")
        println(io,"<text x=\"$left\" y=\"32\" font-size=\"23\" font-weight=\"bold\">$(escape_xml(title))</text>")
        println(io,"<text x=\"$left\" y=\"56\" font-size=\"13\">Media das mesmas 10 instancias | $(escape_xml(metric)) | menor e melhor</text>")
        for tick in 0:5
            value=ymax*tick/5; yy=y(value)
            println(io,"<line x1=\"$left\" x2=\"$right\" y1=\"$yy\" y2=\"$yy\" stroke=\"#e1e6ee\"/>")
            println(io,"<text x=\"$(left-12)\" y=\"$(yy+4)\" text-anchor=\"end\" font-size=\"12\">$(fmt(value))</text>")
        end
        println(io,"<text x=\"22\" y=\"250\" transform=\"rotate(-90 22 250)\" text-anchor=\"middle\" font-size=\"14\">Tempo medio (s)</text>")
        for (method,color,offset) in (("RDP","#1766c5",-14),("NewDP","#ce6928",21))
            points=join(("$(x(i)),$(y(r.means[(problem,method)]))" for (i,r) in enumerate(runs))," ")
            println(io,"<polyline points=\"$points\" fill=\"none\" stroke=\"$color\" stroke-width=\"3\"/>")
            for (i,r) in enumerate(runs)
                value=r.means[(problem,method)]; xx=x(i); yy=y(value)
                println(io,"<circle cx=\"$xx\" cy=\"$yy\" r=\"5\" fill=\"$color\"><title>$(escape_xml(method)): $value s; commit $(r.meta["rdp_commit"]); rodada $(escape_xml(r.meta["run_id"]))</title></circle>")
                println(io,"<text x=\"$xx\" y=\"$(yy+offset)\" text-anchor=\"middle\" fill=\"$color\" font-size=\"12\">$(fmt(value))</text>")
            end
        end
        for (i,r) in enumerate(runs)
            println(io,"<text x=\"$(x(i))\" y=\"432\" text-anchor=\"middle\" font-size=\"13\">$(r.version)</text>")
            println(io,"<text x=\"$(x(i))\" y=\"452\" text-anchor=\"middle\" font-size=\"11\">$(r.meta["rdp_commit"][1:12])</text>")
            counts=r.ev_counts[problem]
            println(io,"<text x=\"$(x(i))\" y=\"476\" text-anchor=\"middle\" fill=\"#217346\" font-size=\"12\">EV RDP = New DP</text>")
            println(io,"<text x=\"$(x(i))\" y=\"494\" text-anchor=\"middle\" fill=\"#217346\" font-size=\"12\" font-weight=\"bold\">$(counts.matched)/$(counts.total) instancias<title>Equivalencia numerica: atol=$(r.ev_atol), rtol=$(r.ev_rtol); todas as repeticoes da instancia devem coincidir.</title></text>")
        end
        println(io,"<text x=\"$left\" y=\"530\" font-size=\"13\" fill=\"#1766c5\">● RDP</text><text x=\"$(left+100)\" y=\"530\" font-size=\"13\" fill=\"#ce6928\">● New DP (medido em cada rodada)</text>")
        println(io,"<text x=\"$left\" y=\"558\" font-size=\"11\">EVs equivalentes dentro das tolerancias de cada experimento; contagem por instancia.</text>")
        println(io,"<text x=\"$left\" y=\"582\" font-size=\"11\">Uma rodada validada por commit; medias descritivas, sem inferencia estatistica.</text></g></svg>")
    end
end

function write_csv(path, header, rows)
    open(path,"w") do io
        for row in (header,rows...)
            println(io,join(("\""*replace(string(v),"\""=>"\"\"")*"\"" for v in row),","))
        end
    end
end

function main(args=ARGS)
    cfg=options(args); root=cfg["root"]; metric=cfg["metric"]
    runs=[inspect_run(r,metric) for r in discover(root)]
    base=first(runs)
    for run in runs
        run.cohort==base.cohort || error("Conjuntos de instancias diferentes entre commits.")
        run.generator_hash==base.generator_hash || error("Geradores de dados diferentes entre commits.")
        for field in ("newdp_commit","instances_sha256","julia_version","warmup","timing_policy","cpu","os","julia_threads")
            run.meta[field]==base.meta[field] || error("Configuracao nao comparavel: $field em $(run.path)")
        end
    end
    if metric in ("Construction_s","Preparation_s")
        println("ATENCAO: as etapas internas de RDP e New DP possuem limites diferentes. Compare a evolucao de cada metodo separadamente.")
    end
    out=joinpath(root,"comparisons",Dates.format(now(),"yyyymmdd_HHMMSS_sss"))
    ispath(out) && error("Saida ja existe: $out"); mkpath(out)
    rows=Any[]
    for problem in ("oil","turbine")
        baseline=base.means[(problem,"RDP")]
        for (i,r) in enumerate(runs)
            rdp=r.means[(problem,"RDP")]; ndp=r.means[(problem,"NewDP")]
            reduction=baseline>0 ? 100*(baseline-rdp)/baseline : ""
            speedup=rdp>0 ? baseline/rdp : ""
            push!(rows,(r.version,r.meta["rdp_commit"],r.meta["run_id"],r.path,
                problem,3,10,r.meta["repetitions"],metric,rdp,ndp,reduction,speedup,
                r.ev_counts[problem].matched,r.ev_counts[problem].total))
            println(problem," | ",r.version," | RDP: ",fmt(rdp)," s | New DP: ",fmt(ndp)," s")
        end
        chart(joinpath(out,"$(problem)_$(metric).svg"),runs,problem,metric)
    end
    write_csv(joinpath(out,"summary.csv"),
        ("Version","RDPCommit","RunId","RunPath","Problem","Size","Instances","Repetitions","Metric","RDPMean_s","NewDPMean_s","RDPReductionVsV1_pct","RDPSpeedupVsV1","EVMatchedInstances","EVTotalInstances"),rows)
    note="Rodada validada mais recente de cada commit. V1 e o commit original 5f5ab64 quando disponivel; demais versoes ordenadas pela primeira rodada validada.\nMedia das repeticoes por instancia e depois das 10 instancias; Oil e Turbine separados.\nNew DP e medido em cada rodada, nao uma referencia congelada. Tempos de aquecimento nao entram.\nAs etapas internas Construction_s/Preparation_s nao possuem os mesmos limites nas duas formulacoes.\nComparacoes dependem tambem das condicoes da maquina e do solver; nao representam significancia estatistica.\n"
    note *= "Commits c1cfbae3c026 e 6949e2737cea excluidos dos graficos e do resumo por decisao do usuario; dados originais preservados. Rotulos atuais: V1=5f5ab64edcab, V2=b7fb6a1a5229, V3=0daefc7091e2 (anteriormente V4).\n"
    write(joinpath(out,"README.txt"),note)
    println("\nGraficos e CSV salvos em: ",out)
    out
end

if abspath(PROGRAM_FILE)==@__FILE__
    main()
end
