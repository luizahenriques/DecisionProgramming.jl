# Exact random-data construction transcribed from Topias's NEW DP scripts at
# ac41d5199e335f27f7c62fc90d440c82003b4f8c (Oil/Turbine).
# Changes to the original scripts must be revalidated before using these helpers.
module BenchmarkInstances
export build_oil_instance, build_turbine_instance, build_oil_diagram, build_turbine_diagram, fingerprint
using Random, SHA
import DecisionProgramming
const DP = DecisionProgramming

function build_oil_instance(No_tests::Int, seed::Int)
    No_states = 3
    O = zeros(No_states)
    S = zeros(No_states, No_states)
    T = zeros(No_tests, 2, No_states, No_states + 1)
    V = zeros(2, No_tests)
    U = zeros(No_states, 2)

    x_O = rand(Xoshiro(seed), No_states)
    O[:] = x_O ./ sum(x_O)
    for i in 1:No_states
        x_S = rand(Xoshiro(seed + 1), No_states)
        S[i, :] = x_S ./ sum(x_S)
    end
    for i in 1:No_tests, j in 1:No_states
        x_T = [0, rand(Xoshiro(seed + 2), No_states)...]
        T[i, 1, j, :] = x_T ./ sum(x_T)
        T[i, 2, j, :] = [1, zeros(No_states)...]
    end
    for i in 1:No_tests
        x_V = rand(Xoshiro(seed + 3), 1:50)
        V[1, i] = -x_V
        V[2, i] = 0
    end
    x_U = sort(rand(Xoshiro(seed + 4), 100:1000, No_states))
    x_U[1] = 0
    c_D = rand(Xoshiro(seed + 5), 50:90)
    for i in 1:No_states
        U[i, 1] = x_U[i] - c_D
        U[i, 2] = 0
    end
    scaler = abs(-c_D + sum(V[1, i] for i in 1:No_tests) - 1)
    return (; No_states, No_tests, seed, O, S, T, V, U, scaler)
end

function build_turbine_instance(No_states::Int, seed::Int)
    x_V = rand(Xoshiro(seed), No_states)
    PSH = x_V ./ sum(x_V)

    PSS = zeros(No_states, No_states)
    x_V = rand(Xoshiro(seed + 1), No_states, No_states)
    for i in 1:No_states
        PSS[i, :] = x_V[i, :] ./ sum(x_V[i, :])
    end

    PTS = zeros(No_states, No_states)
    x_V = rand(Xoshiro(seed + 2), No_states, No_states)
    for i in 1:No_states
        PTS[i, :] = x_V[i, :] ./ sum(x_V[i, :])
    end

    PSE = zeros(No_states, No_states, No_states)
    x_V = rand(Xoshiro(seed + 3), No_states, No_states, No_states)
    for i in 1:No_states, j in 1:No_states
        PSE[i, j, :] = x_V[i, j, :] ./ sum(x_V[i, j, :])
    end

    PTE = zeros(No_states, No_states)
    x_V = rand(Xoshiro(seed + 4), No_states, No_states)
    for i in 1:No_states
        PTE[i, :] = x_V[i, :] ./ sum(x_V[i, :])
    end

    PSR = zeros(No_states, No_states, 2, No_states + 1)
    x_V = rand(Xoshiro(seed + 5), No_states, No_states, No_states)
    for i in 1:No_states, j in 1:No_states
        PSR[i, j, 1, :] = [0, x_V[i, j, :] ./ sum(x_V[i, j, :])...]
        PSR[i, j, 2, :] = [1, zeros(No_states)...]
    end

    PTR = zeros(No_states, No_states, No_states + 1, 2, No_states + 1)
    x_V = rand(Xoshiro(seed + 6), No_states, No_states, No_states + 1, No_states + 1)
    for i in 1:No_states, j in 1:No_states, k in 1:No_states+1
        PTR[i, j, k, 1, :] = x_V[i, j, k, :] ./ sum(x_V[i, j, k, :])
        PTR[i, j, k, 2, :] = [1, zeros(No_states)...]
    end

    PTF = zeros(3, No_states, No_states)
    x_V = rand(Xoshiro(seed + 7), 3, No_states, No_states)
    for i in 1:3, j in 1:No_states
        PTF[i, j, :] = x_V[i, j, :] ./ sum(x_V[i, j, :])
    end

    U = zeros(3, No_states, 2)
    profits = sort(rand(Xoshiro(seed + 8), 100:1000, No_states))
    costs = Dict([1, 2, 3] .=> sort(rand(Xoshiro(seed + 9), 50:90, 3)))
    costs2 = Dict([1, 2] .=> sort(rand(Xoshiro(seed + 10), 10:40, 2)))
    scaler = abs(minimum(profits) - maximum(collect(values(costs))) - maximum(collect(values(costs2))) - 1)
    for j in 1:No_states, i in 1:3, k in 1:2
        U[i, j, k] = profits[j] - costs[i] - costs2[k] + scaler
    end
    return (; No_states, seed, PSH, PSS, PTS, PSE, PTE, PSR, PTR, PTF, U, scaler)
end

function fingerprint(a)
    io = IOBuffer()
    for (k, val) in pairs(a)
        if val isa AbstractArray{<:Real}
            write(io, string(k, "=", size(val), ";"))
            write(io, collect(reinterpret(UInt8, vec(Float64.(val)))))
        elseif val isa Real
            write(io, string(k, "=", val, ";"))
        end
    end
    return bytes2hex(sha256(take!(io)))
end

# Build equivalent influence diagrams. Unlike Topias's Old DP oil script,
# use the NEW DP's actual test costs V and drilling payoff U (not the Old DP's
# differing payoff arrays). Add the New DP's scaler once to drilling payoff.
function build_oil_diagram(a)
    n = a.No_states
    m = a.No_tests
    diagram = DP.InfluenceDiagram()
    DP.add_node!(diagram, DP.ChanceNode("O", [], ["$i" for i in 1:n]))
    DP.add_node!(diagram, DP.ChanceNode("S", ["O"], ["$i" for i in 1:n]))
    for i in 1:m
        DP.add_node!(diagram, DP.DecisionNode("T$i", [], ["yes", "no"]))
        DP.add_node!(diagram, DP.ValueNode("C$i", ["T$i"]))
        DP.add_node!(diagram, DP.ChanceNode("Tr$i", ["S", "T$i"], ["N/A"; ["$j" for j in 1:n]]))
    end
    DP.add_node!(diagram, DP.DecisionNode("D", ["Tr$i" for i in 1:m], ["yes", "no"]))
    DP.add_node!(diagram, DP.ValueNode("P", ["O", "D"]))
    DP.generate_arcs!(diagram)
    DP.add_probabilities!(diagram, "O", a.O)
    DP.add_probabilities!(diagram, "S", a.S)
    for i in 1:m
        # ProbabilityMatrix order is [S, T_i, Tr_i].
        DP.add_probabilities!(diagram, "Tr$i", permutedims(a.T[i, :, :, :], (2, 1, 3)))
        DP.add_utilities!(diagram, "C$i", a.V[:, i])
    end
    DP.add_utilities!(diagram, "P", a.U .+ a.scaler)
    return diagram
end

function build_turbine_diagram(a)
    n = a.No_states
    states() = ["$i" for i in 1:n]
    diagram = DP.InfluenceDiagram()
    DP.add_node!(diagram, DP.ChanceNode("H", [], states()))
    DP.add_node!(diagram, DP.ChanceNode("SS", ["H"], states()))
    DP.add_node!(diagram, DP.ChanceNode("TS", ["H"], states()))
    DP.add_node!(diagram, DP.ChanceNode("SE", ["SS", "TS"], states()))
    DP.add_node!(diagram, DP.ChanceNode("TE", ["TS"], states()))
    DP.add_node!(diagram, DP.DecisionNode("ID", ["SE", "TE"], ["yes", "no"]))
    DP.add_node!(diagram, DP.ChanceNode("SR", ["SE", "SS", "ID"], ["N/A"; states()]))
    DP.add_node!(diagram, DP.ChanceNode("TR", ["TE", "TS", "SR", "ID"], ["N/A"; states()]))
    DP.add_node!(diagram, DP.DecisionNode("MD", ["TR", "SR"], ["none", "level 1", "level 2"]))
    DP.add_node!(diagram, DP.ChanceNode("TF", ["MD", "TS"], states()))
    DP.add_node!(diagram, DP.ValueNode("U", ["MD", "TF", "ID"]))
    DP.generate_arcs!(diagram)
    for (name, array) in (("H", a.PSH), ("SS", a.PSS), ("TS", a.PTS),
                          ("SE", a.PSE), ("TE", a.PTE), ("SR", a.PSR),
                          ("TR", a.PTR), ("TF", a.PTF))
        DP.add_probabilities!(diagram, name, array)
    end
    DP.add_utilities!(diagram, "U", a.U)
    return diagram
end
end # module
