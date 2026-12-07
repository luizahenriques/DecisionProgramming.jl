# [Observable Segment Based Model](@id observable-segment-based-model)
## Introduction

This section presents an improvement proposed by Terho et al.[^4] to the path-based model used in the previous Decision Programming (DP) formulation proposed by Salo et al.[^1]. It was established that the compatibility of a path with a decision strategy depends only on the states at decision nodes and the chance states observed by the decision maker at each decision point. Therefore, paths with the same states at decision nodes and the same observed chance states can be aggregated. The implementation of this formulation gave rise to the **Reformulated Decision Programming (RDP)** model type.
This new approach can significantly reduce the number of variables in the optimization problem and make some previously intractable influence diagrams tractable. Examples include influence diagrams with a finer state-space discretization of random variables defined on continuous domains and those with an increasing number of decision and chance nodes.



## Observation set


**Observation set** refers to the set of nodes whose states can be observed by the decision maker during the decision process.
In Influence Diagrams, the observation set is the set of nodes formed by decision nodes and the chance nodes whose states can be observed by the decision maker.

Let
$$
C_I = \{c \in C \mid \exists d \in D \text{ s.t. } c \in I(d)\}.
$$

Formally, the **observation set** is defined as
$$
O = D \cup C_I,
$$
where $D$ is the set of decision nodes, $C$ is the set of chance nodes, and $I(d)$ is the information set of decision node $d$. Thus, $C_I$ contains the chance nodes observed by at least one decision node.

The remaining chance nodes $C∖O$ are unobserved. They still determine path probabilities and path utilities, but no local decision strategy depends on their states.

## Observable segments

The observable segment $𝐬_{O}$ is a segment of a path that includes only the states of the nodes in the observation set $O$. So, if we have a path $s$ consisting of one state from each node, its observable segment is obtained by selecting only the states corresponding to the nodes in $O$.

We denote by $E^{>}(𝐬_O)$ the set of all paths in $𝐒^{>}$ (all complete paths with positive probability) that share the observable segment $𝐬_O$:

$$
E^{>}(𝐬_O) = \{𝐬' \in 𝐒^{>} \mid 𝐬'_O = 𝐬_O\}.
$$

The observable segment $𝐬_O$ determines the values of the path compatibility variables in the sense that if $x(𝐬) = 1$ for some $𝐬 \in E^{>}(𝐬_O)$, then $x(𝐬') = 1$ for every $𝐬' \in E^{>}(𝐬_O)$.

## Utility of observable segments

In the previous path-based formulation, the utility was associated with entire paths. Now, each observable segment will have an expected utility associated with it, which is the sum of the utilities of all paths that share the same observable segment, weighted by their probabilities.

Formally, the expected utility of an observable segment is given by
$$E_U(𝐬_{O})=∑_{𝐬∈E^{>}(𝐬_{O})} p(𝐬)\,U(𝐬). $$

where $p(𝐬)$ is the probability of path $𝐬$ and $U(𝐬)$ is the utility of path $𝐬$.


## Decision Model

The **Reformulated Decision Programming (RDP) model** is the mixed-integer linear program obtained from the path-based decision model by aggregating the path compatibility variables $x(𝐬)$ into observable segment compatibility variables $y(𝐬_O)$. 



For the expected value objective, the model is

$$\underset{z,\,y}{\text{maximize}}\quad ∑_{𝐬_O∈𝐒_O} E_U(𝐬_O)\,y(𝐬_O), \tag{1}$$



### Decision Variables
The decision variables are the same as in the path-based model. Constraint $(2)$ defines them as binary variables and constraint $(3)$ states that only one decision alternative $s_j$ must be chosen for each information state $𝐬_{I(j)}$.

$$z(s_j∣𝐬_{I(j)}) ∈ \{0,1\},\quad ∀j∈D, s_j∈S_j, 𝐬_{I(j)}∈𝐒_{I(j)} \tag{2}$$

$$∑_{s_j∈S_j} z(s_j∣𝐬_{I(j)})=1,\quad ∀j∈D, 𝐬_{I(j)}∈𝐒_{I(j)} \tag{3}$$

### Observable Segment Compatibility Variables

For each observable segment $𝐬_{O}$, we define a continuous variable $y(𝐬_{O})$ that indicates whether the segment is compatible with the chosen decisions:

$$
y(𝐬_{O}) \in [0,1], \quad \forall 𝐬_{O} \in 𝐒_{O}.
\tag{4}
$$

The observable segment compatibility variables are linked to the decision variables through constraints that ensure consistency between the chosen decisions and the observable segments. Specifically, for each observable segment $𝐬_{O}$, the variable $y(𝐬_{O})$ can only be $1$ if all the corresponding decision variables $z(s_j∣𝐬_{I(j)})$ are compatible with $𝐬_{O}$. This relationship is captured by the constraint:

$$
\sum_{s_O \in E_O(s_d, s_{I(d)})} y(s_O)
\le \Gamma(s_d \mid s_{I(d)})\,z(s_d \mid s_{I(d)}),
\qquad \forall d \in D,\; s_d \in S_d,\; s_{I(d)} \in S_{I(d)}.
\tag{5}
$$

The parameter $\Gamma(s_d \mid s_{I(d)})$ limits how many observable segments can be active at the same time when the strategy selects $s_d$ given the information state $s_{I(d)}$. More information about $\Gamma(s_d \mid s_{I(d)})$ can be found in Gamma RDP technical note[^5].

To strengthen the LP relaxation, we can add the following constraint for each combination of observed chance states:

$$
\sum_{s_O \in E_O(s_{C_I})} y(s_O) \le 1,
\qquad \forall s_{C_I} \in S_{C_I}.\tag{6}
$$


### Final Formulation

The observable-segment-based model can now be summarized as the following mixed-integer linear program:

$$
\begin{aligned}
\max_{z,y}\quad
&\sum_{𝐬_O \in 𝐒_O} E_U(𝐬_O)\,y(𝐬_O)
&&  \\[6pt]
\text{s.t.}\quad
&\sum_{s_d \in S_d} z(s_d \mid 𝐬_{I(d)}) = 1,
&\quad& \forall d \in D,\; 𝐬_{I(d)} \in 𝐒_{I(d)}
&\quad&  \\[6pt]
&\sum_{𝐬_O \in E_O(s_d, 𝐬_{I(d)})} y(𝐬_O)
\le \Gamma(s_d \mid 𝐬_{I(d)})\,z(s_d \mid 𝐬_{I(d)}),
&& \forall d \in D,\; s_d \in S_d,\; 𝐬_{I(d)} \in 𝐒_{I(d)}
&&  \\[6pt]
&\sum_{𝐬_O \in E_O(𝐬_{C_I})} y(𝐬_O) \le 1,
&& \forall 𝐬_{C_I} \in 𝐒_{C_I}
&&  \\[6pt]
&z(s_d \mid 𝐬_{I(d)}) \in \{0,1\},
&& \forall d \in D,\; s_d \in S_d,\; 𝐬_{I(d)} \in 𝐒_{I(d)}
&&  \\[6pt]
&y(𝐬_O) \in [0,1],
&& \forall 𝐬_O \in 𝐒_O.
&& 
\end{aligned}
$$

## References
[^1]: Salo, A., Andelmin, J., & Oliveira, F. (2022). Decision programming for mixed-integer multi-stage optimization under uncertainty. European Journal of Operational Research, 299(2), 550-565.

[^2]: Hölsä, O. (2020). Decision Programming Framework for Evaluating Testing Costs of Disease-Prone Pigs. Retrieved from [http://urn.fi/URN:NBN:fi:aalto-202009295618](http://urn.fi/URN:NBN:fi:aalto-202009295618)

[^3]: Hankimaa, H., Herrala, O., Oliveira, F., Tollander de Balsch, J. (2023). DecisionProgramming.jl -- A framework for modelling decision problems using mathematical programming. Retrieved from [https://arxiv.org/abs/2307.13299](https://arxiv.org/abs/2307.13299)

[^4]: Terho, T., Oliveira, F., Salo, A., & Munari, P. (2026). An efficient mixed-integer linear programming formulation for solving influence diagrams. Retrieved from [https://arxiv.org/abs/2601.08460](https://arxiv.org/abs/2601.08460)

[^5]: Technical note on the upper bound Γ of the observable-segment-based model: [Gamma\_RDP.pdf](Gamma_RDP.pdf).
