# Passo a passo: novo benchmark RDP

Da alteração local até a comparação dos resultados. Todos os comandos são executados por você; este arquivo não executa testes automaticamente.

## Pastas utilizadas

| Finalidade | Pasta |
| --- | --- |
| Código do DecisionProgramming | `G:\My Drive\Doutorado\Aalto\DecisionProgramming.jl` |
| Ambiente, configuração e scripts do benchmark | `G:\My Drive\Doutorado\Aalto\RDPBenchmarks` |

## 1. Conferir a alteração — PowerShell

Salve os arquivos editados no VS Code. No terminal PowerShell:

```powershell
Set-Location "G:\My Drive\Doutorado\Aalto\DecisionProgramming.jl"
git branch --show-current
git log -1 --format="%H%n%s"
git status --short
git diff -- src/decision_model.jl
```

Confira se o diff contém somente as mudanças que deseja testar. Se abrir uma visualização paginada, pressione Q para sair.

## 2. Registrar e publicar a alteração — PowerShell

Inclua explicitamente os arquivos que pertencem à alteração. Para a mudança atual:

```powershell
git add -- src/decision_model.jl
git commit -m "Group observable segments before building strategy constraints"
git push
git rev-parse HEAD
```

Para alterações futuras, adapte a mensagem do commit e os arquivos incluídos. Copie o hash completo retornado. Confirme que o push terminou sem erro: o benchmark instala o commit publicado no GitHub.

## 3. Atualizar experiment.toml — PowerShell e editor

```powershell
Set-Location "G:\My Drive\Doutorado\Aalto\RDPBenchmarks"
code experiment.toml
```

Na seção existente `[rdp]`, substitua somente o valor de `commit`:

```toml
commit = "HASH_COMPLETO_DO_NOVO_COMMIT"
```

Na seção existente `[benchmark]`, confira:

```toml
warmup = true
repetitions = 3
```

Não duplique as seções. Preserve os demais campos, as instâncias, as sementes e os parâmetros usados na referência. Os benchmarks Oil e Turbine que estamos comparando usam `probability_cut=false`. Salve o arquivo.

## 4. Instalar o commit no ambiente do benchmark

Alterar experiment.toml não instala o novo código. É necessário atualizar também o pacote desse ambiente.

Na pasta RDPBenchmarks, execute no PowerShell:

```powershell
julia --project=.
```

Quando aparecer `julia>`, execute os comandos abaixo, substituindo o hash pelo mesmo valor usado em experiment.toml:

```julia
using Pkg

Base.active_project()

Pkg.add(PackageSpec(
    url = "https://github.com/luizahenriques/DecisionProgramming.jl",
    rev = "HASH_COMPLETO_DO_NOVO_COMMIT",
))

Pkg.status()
```

O projeto ativo deve ser:

```text
G:\My Drive\Doutorado\Aalto\RDPBenchmarks\Project.toml
```

Confira diretamente se o Manifest registra o mesmo hash da configuração:

```julia
using TOML

config = TOML.parsefile("experiment.toml")
manifest = TOML.parsefile("Manifest.toml")
dp = only(manifest["deps"]["DecisionProgramming"])

println("Configurado: ", config["rdp"]["commit"])
println("Instalado:   ", get(dp, "repo-rev", ""))
println("Iguais:      ", get(dp, "repo-rev", "") == config["rdp"]["commit"])
```

O último resultado deve ser `true`. Depois saia do Julia:

```julia
exit()
```

Use o REPL para o Pkg.add, como acima. O comando com `julia -e` que tentamos anteriormente perdeu as aspas no PowerShell e gerou um ParseError.

## 5. Executar o benchmark — PowerShell

Já de volta ao PowerShell, na pasta RDPBenchmarks:

```powershell
julia --project=. .\scripts\run_benchmark.jl
```

Aguarde o término. A rodada usa o aquecimento e as repetições definidos em experiment.toml. As medições devem manter as mesmas condições da referência: computador, instâncias, sementes e parâmetros.

Os resultados ficam em uma pasta própria:

```text
results\<prefixo_do_commit>\<data_hora>\
```

Confira se a execução terminou sem erros e se a rodada gerou `VALIDATED.txt`. Se houver falha de validação, investigue-a antes de interpretar os tempos; não crie esse marcador manualmente.

O script de comparação seleciona apenas rodadas validadas. Os resultados anteriores permanecem preservados.

## 6. Comparar o tempo total — PowerShell

```powershell
julia --project=. .\scripts\compare_results.jl
```

A métrica padrão é `WallTime_s`.

## 7. Comparar o tempo de construção — PowerShell

```powershell
julia --project=. .\scripts\compare_results.jl --metric=Construction_s
```

Para alterações na construção das restrições, esta é a métrica mais diretamente relacionada ao código alterado. Confira também o efeito no tempo total. `Construction_s` e todo o tempo fora do solver não são necessariamente a mesma medida.

Os comparativos são gravados em:

```text
comparisons\<timestamp>\
```

Abra o `summary.csv` da comparação correspondente. Cada execução de comparação pode criar uma nova pasta; confira a métrica do relatório para não misturar os resultados.

## 8. Comandos prontos para rodar as comparações

Execute estes comandos no terminal PowerShell do VS Code, depois que o benchmark tiver terminado e a rodada estiver validada. Eles leem os resultados salvos; não executam novamente as otimizações.

### Comparar o tempo total

```powershell
Set-Location "G:\My Drive\Doutorado\Aalto\RDPBenchmarks"
julia --project=. .\scripts\compare_results.jl --metric=WallTime_s
```

Anote a pasta indicada ao final da execução. Ela contém o comparativo dessa métrica.

### Comparar o tempo de construção do modelo

```powershell
Set-Location "G:\My Drive\Doutorado\Aalto\RDPBenchmarks"
julia --project=. .\scripts\compare_results.jl --metric=Construction_s
```

Esta é a comparação principal para a alteração no agrupamento dos segmentos. Aguarde cada comando terminar antes de executar o seguinte.

### Comparar o tempo do solver, se quiser detalhar o resultado

```powershell
Set-Location "G:\My Drive\Doutorado\Aalto\RDPBenchmarks"
julia --project=. .\scripts\compare_results.jl --metric=Solver_s
```

### Localizar e abrir os relatórios

Abrir a pasta com todas as comparações:

```powershell
Invoke-Item .\comparisons
```

Listar os arquivos summary.csv, dos mais recentes para os mais antigos:

```powershell
Get-ChildItem -LiteralPath .\comparisons -Recurse -File -Filter summary.csv |
    Sort-Object LastWriteTime -Descending |
    Select-Object LastWriteTime, FullName
```

Abrir o summary.csv mais recente no aplicativo padrão:

```powershell
$ultimoResumo = Get-ChildItem -LiteralPath .\comparisons -Recurse -File -Filter summary.csv |
    Sort-Object LastWriteTime -Descending |
    Select-Object -First 1

if ($null -ne $ultimoResumo) {
    Invoke-Item -LiteralPath $ultimoResumo.FullName
} else {
    Write-Host "Nenhum summary.csv encontrado em comparisons."
}
```

O arquivo mais recente corresponde à última comparação executada, não necessariamente ao tempo total. Confira a métrica no relatório e a pasta impressa pelo script. Para analisar aqui, envie o summary.csv da métrica desejada.

## 9. Interpretar a comparação

- O script seleciona a rodada validada mais recente de cada commit.
- Oil e Turbine são avaliados separadamente.
- Confira a equivalência dos resultados antes de concluir que uma versão é melhor.
- Compare os tempos com a referência usando o mesmo protocolo de aquecimento e repetições.
- Uma melhoria na construção pode ter efeito pequeno no tempo total quando o solver domina a execução.
- Uma diferença pequena de tempo pode refletir variação entre execuções; não basta um único valor para afirmar um ganho consistente.

## Referências de versão

| Versão | Commit |
| --- | --- |
| V1 | `5f5ab64edcabfb31e243b1b5aa87289e5e7c9ffc` |
| V2 | `b7fb6a1a5229c00cf06b99b9dd72cd9636fc6e91` |
| V3 (antiga V4, renomeada) | `0daefc7091e22b2a9f9e87bea7f90b4baa4af5d4` |
| Novo teste de agrupamento | `cbade2dfbdd79c08093c592ede9551a42632a7ee` |

O novo commit deve aparecer como V4 se for o próximo commit novo incluído pelo comparador. O hash é a identificação definitiva da versão; confira-o no relatório.

## Erros que encontramos e como resolver

| Mensagem ou situação | Causa e ação |
| --- | --- |
| `O commit instalado do RDP difere de experiment.toml.` | Configuração e pacote instalado estão diferentes. Execute o passo 4 usando exatamente o hash do experiment.toml. |
| `ParseError` com `url=https://...` sem aspas | As aspas se perderam na passagem PowerShell → Julia. Execute Pkg.add dentro do REPL Julia, como no passo 4. |
| `using Pkg` dá erro no PowerShell | É código Julia. Execute depois de abrir o REPL e aparecer `julia>`. |
| Commit não é encontrado pelo Pkg.add | Confira o hash, o repositório e se o git push terminou com sucesso. |
| Ambiente ativo é `...\.julia\environments\v1.11\Project.toml` ou o ambiente Aalto | Saia do REPL, entre em RDPBenchmarks no PowerShell e abra `julia --project=.`. |

## Sequência resumida

Salvar alteração → conferir diff → commit → push → copiar hash → atualizar experiment.toml → instalar o mesmo hash no ambiente RDPBenchmarks → executar benchmark → conferir validação → gerar comparativos.
