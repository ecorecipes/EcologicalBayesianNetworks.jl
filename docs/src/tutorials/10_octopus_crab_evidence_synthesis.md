# Feedback loops, qualitative evidence synthesis, and multi-objective screening for octopus biocontrol
Simon Frost

- [Overview](#overview)
  - [What this is and is not](#what-this-is-and-is-not)
- [Setup](#setup)
- [Part 1: Signed, delayed feedback structure
  (`CausalLoopDiagrams.jl`)](#part-1-signed-delayed-feedback-structure-causalloopdiagramsjl)
  - [Qualitative stability and press-perturbation sign
    indeterminacy](#qualitative-stability-and-press-perturbation-sign-indeterminacy)
- [Part 2: Exact-rational qualitative evidence-synthesis influence
  diagram](#part-2-exact-rational-qualitative-evidence-synthesis-influence-diagram)
- [Part 3: Exact multi-objective Pareto screening
  (`DecisionAnalysis.jl`)](#part-3-exact-multi-objective-pareto-screening-decisionanalysisjl)
- [Part 4: Why mutual information does not equal value of
  information](#part-4-why-mutual-information-does-not-equal-value-of-information)
- [Management takeaways](#management-takeaways)
- [References](#references)

## Overview

Invasive Atlantic blue crabs (*Callinectes sapidus*) have severely
damaged native clam and mussel fisheries across Mediterranean coastal
lagoons, prompting proposals such as Emilia-Romagna’s 2026 **Octo-Blu**
pilot to release ~150,000 common octopus (*Octopus vulgaris*) paralarvae
alongside artificial dens as a biological control intervention. Yet
empirical evidence on *O. vulgaris* as a crab biocontrol agent is
sharply asymmetric: captive consumption trials and sporadic wild
sightings confirm that octopuses *can* eat adult blue crabs
([Falco et al. 2025](#ref-Falco2025);
[Fernández et al.
2025](#ref-Fernandez2025)), whereas key population-level mechanisms —
spatial mismatch with warm brackish lagoons ([Garside et al.
2015](#ref-Garside2015); [Arechavala-Lopez et
al. 2019](#ref-ArechavalaLopez2019)), sandy-substrate burial and
size refuges ([Livore et al.
2025](#ref-Livore2025)), open coastal larval supply ([Marchessaux et al.
2023](#ref-Marchessaux2023); [Shauer et al.
2026](#ref-Shauer2026)), adult-on-juvenile crab cannibalism ([Grosholz
et al. 2021](#ref-Grosholz2021)), semelparous Shepherd overcompensation
([Roa-Ureta et al. 2021](#ref-RoaUreta2021);
[Zaragoza et al. 2026](#ref-Zaragoza2026)),
non-target diet shifts toward native fish and bivalves
([Zaragoza et al. 2026](#ref-Zaragoza2026);
[Baba et al. 2024](#ref-Baba2024)), and
octopus aquaculture welfare ([Powell et al.
2022](#ref-Powell2022)) — remain poorly quantified in the field.

This vignette is the first in a six-part assessment series across the
`ecorecipes` ecosystem. Before committing to parametric differential
equations or spatial simulations, it asks three foundational screening
questions using three composable tools:

1.  **Qualitative feedback structure (`CausalLoopDiagrams.jl`):** When
    predation, cannibalism, shelter competition, and alternative prey
    operate simultaneously, does qualitative ecological structure alone
    even determine the *sign* of adding octopuses on juvenile crabs or
    native bivalves?
2.  **Exact-rational evidence synthesis (`InfluenceDiagrams.jl` +
    `DecisionAnalysis.jl`):** Translating the literature’s evidence
    hierarchy into an exact `Rational{BigInt}` influence diagram over
    seven candidate interventions (including `:no_intervention` as
    baseline and `:nonnative_introduction` as a prospective biosecurity
    stress test), which options survive exact three-objective Pareto
    screening?
3.  **Prediction versus decision relevance
    (`BayesianNetworkInference.jl` + `DecisionAnalysis.jl`):** Why do
    the monitoring variables with the highest **mutual information**
    with crab suppression (`AdriaticPlanktonTow` observing regional
    larval openness) often have **zero expected value of sample
    information (EVSI)**, whereas variables with lower mutual
    information (`JuvenileTrapRatio`, `LagoonSalinityProxy`) dominate
    the value of pilot monitoring?

### What this is and is not

| Element | Provenance | Scope & caveats |
|----|----|----|
| Captive *O. vulgaris* feeding capacity (415 g/day adult, 272 g/day subadult soft tissue; 53.9 ± 9.6% soft-tissue share) | Published empirical anchor ([Falco et al. 2025](#ref-Falco2025)) | 15 octopuses, 18 °C, salinity 36.5, ad-libitum after 24 h fast; identifies neither field diet share nor a low-density functional response. |
| Wild predation on mature/ovigerous females & coastal home range (8.0 → 2.5 ind/ha; 121.8 m activity radius) | Published empirical anchors ([Fernández et al. 2025](#ref-Fernandez2025); [Arechavala-Lopez et al. 2019](#ref-ArechavalaLopez2019)) | Confirms wild capability and localized reef fidelity, not population-level crab kill rate; PIT loss confounds mortality and emigration. |
| Semelparity (12–20 mo), diet shift near ~11 cm ML, Shepherd stock–recruitment, and welfare risks | Published empirical anchors ([Zaragoza et al. 2026](#ref-Zaragoza2026); [Roa-Ureta et al. 2021](#ref-RoaUreta2021); [Powell et al. 2022](#ref-Powell2022)) | Fecundity (75k–292k oocytes) is not settler count; no published Octo-Blu release-to-settlement survival curve or BACI crab decline exists. |
| Crab juvenile pulses (15 ± 8 m⁻²), Adriatic heterogeneity, Seadrift Hydra rebound (125k → \<10k → 300k), & $\delta^{15}\text{N}$ bias (−1.1‰) | Published empirical anchors ([Marchessaux et al. 2023](#ref-Marchessaux2023); [Shauer et al. 2026](#ref-Shauer2026); [Grosholz et al. 2021](#ref-Grosholz2021); [Prado Villegas et al. 2024](#ref-Prado2024)) | Hydra dynamics come from *Carcinus maenas* and serve as a structural warning; Prado et al.’s fractionation bias warns against naive isotope diet proxies. |
| Comparative habitat/size refuges, MPA biotic resistance, & alternative prey | Published comparative context ([Livore et al. 2025](#ref-Livore2025); [Garside et al. 2015](#ref-Garside2015); [Noè et al. 2018](#ref-Noe2018); [Baba et al. 2024](#ref-Baba2024)) | *O. tehuelchus*–*C. maenas* size refuge (~70 mm CW) and mangrove refuges are comparative analogues, not Adriatic parameter measurements. |
| Exact rational CPTs, survey likelihoods, and `0–100` ecological/welfare utility indices | **Illustrative decision model** | Encodes the qualitative evidence hierarchy transparently in ecological/individual units (no fabricated €/crab prices) to test structural screening and VOI principles. |

## Setup

``` julia
ENV["GKSwstype"] = "100"

using Random
using Statistics
using CausalLoopDiagrams
using EcologicalBayesianNetworks
using BayesianNetworks
using BayesianNetworkInference
using InfluenceDiagrams
using DecisionAnalysis
using Plots

gr()
```

    Plots.GRBackend()

## Part 1: Signed, delayed feedback structure (`CausalLoopDiagrams.jl`)

We first assemble the qualitative ecological interactions documented in
the review as a signed, delayed causal loop diagram over seven state
variables:

- **Direct predation & prey subsidy:** `:OctopusStock` suppresses
  `:AdultCrabs` and `:JuvenileCrabs` while benefiting from `:AdultCrabs`
  prey ([Falco et al. 2025](#ref-Falco2025);
  [Fernández et al.
  2025](#ref-Fernandez2025)).
- **Delayed Hydra cannibalism loop:** `:AdultCrabs` immediately
  cannibalise `:JuvenileCrabs` (`-`), while `:JuvenileCrabs` mature into
  `:AdultCrabs` after a developmental delay (`+`, delayed) ([Grosholz et
  al. 2021](#ref-Grosholz2021)).
- **Delayed reproductive surge:** `:AdultCrabs` generate a seasonal
  spawning pulse `:CrabRecruitment` (`+`, delayed) that feeds
  `:JuvenileCrabs` (`+`) ([Marchessaux et al.
  2023](#ref-Marchessaux2023)).
- **Delayed Shepherd shelter overcompensation:** `:OctopusStock`
  depletes unoccupied `:OctopusShelter` (`-`), which regulates
  subsequent settled `:OctopusStock` after a cohort lag (`+`, delayed)
  ([Roa-Ureta et al.
  2021](#ref-RoaUreta2021); [Arechavala-Lopez et
  al. 2019](#ref-ArechavalaLopez2019)).
- **Generalist diet shift & non-target grazing:** `:OctopusStock` feeds
  on `:AlternativePrey` (fish and native crustaceans, sustaining
  octopuses even when crabs decline; Zaragoza et
  al. ([2026](#ref-Zaragoza2026)); Baba et
  al. ([2024](#ref-Baba2024))) and directly consumes
  `:NativeBivalves`, which are simultaneously grazed by both adult and
  juvenile blue crabs.

``` julia
cld = causal_loop_diagram([
    (:OctopusStock, :AdultCrabs) => NEGATIVE,
    (:OctopusStock, :JuvenileCrabs) => NEGATIVE,
    (:AdultCrabs, :OctopusStock) => POSITIVE,
    (:AdultCrabs, :JuvenileCrabs) => NEGATIVE,
    delayed((:AdultCrabs, :CrabRecruitment) => POSITIVE),
    (:CrabRecruitment, :JuvenileCrabs) => POSITIVE,
    delayed((:JuvenileCrabs, :AdultCrabs) => POSITIVE),
    (:OctopusStock, :OctopusShelter) => NEGATIVE,
    delayed((:OctopusShelter, :OctopusStock) => POSITIVE),
    (:OctopusStock, :AlternativePrey) => NEGATIVE,
    (:AlternativePrey, :OctopusStock) => POSITIVE,
    (:AdultCrabs, :NativeBivalves) => NEGATIVE,
    (:JuvenileCrabs, :NativeBivalves) => NEGATIVE,
    (:OctopusStock, :NativeBivalves) => NEGATIVE,
])

println("Factors (", nfactors(cld), "): ", join(factor_names(cld), ", "))
println("Links:   ", nlinks(cld))
```

    Factors (7): OctopusStock, AdultCrabs, JuvenileCrabs, CrabRecruitment, OctopusShelter, AlternativePrey, NativeBivalves
    Links:   14

``` julia
to_graphviz(cld)
```

![](10_octopus_crab_evidence_synthesis_files/figure-commonmark/cell-4-output-1.svg)

Enumerating every elementary feedback cycle recovers all six mechanisms
highlighted in the empirical review — one delayed reinforcing loop (crab
spawning recruitment) and five balancing loops (four of them delayed):

``` julia
ls = loops(cld)
dls = delayed_loops(cld)
println("Total feedback loops: ", length(ls),
        " (reinforcing = ", count(reinforcing, ls),
        ", balancing = ", count(balancing, ls),
        ", delayed = ", length(dls), ")\n")
for lp in ls
    kind = reinforcing(lp) ? "R" : "B"
    lag  = is_delayed(lp) ? "delayed" : "instant"
    println("  [", kind, ", len=", loop_length(lp), ", ", lag, "]  ", lp)
end
```

    Total feedback loops: 6 (reinforcing = 1, balancing = 5, delayed = 4)

      [B, len=2, delayed]  AdultCrabs -> JuvenileCrabs -> AdultCrabs (-, balancing, delayed)
      [B, len=2, instant]  OctopusStock -> AdultCrabs -> OctopusStock (-, balancing, instantaneous)
      [B, len=2, instant]  OctopusStock -> AlternativePrey -> OctopusStock (-, balancing, instantaneous)
      [B, len=2, delayed]  OctopusStock -> OctopusShelter -> OctopusStock (-, balancing, delayed)
      [R, len=3, delayed]  AdultCrabs -> CrabRecruitment -> JuvenileCrabs -> AdultCrabs (+, reinforcing, delayed)
      [B, len=3, delayed]  OctopusStock -> JuvenileCrabs -> AdultCrabs -> OctopusStock (-, balancing, delayed)

A three-node motif census shows the recurring structural building blocks
— notably coupled predator–prey loops feeding a shared downstream
resource (`NativeBivalves`) and opposed direct versus indirect pathways:

``` julia
mc = motif_census(["octopus_biocontrol" => cld]; size = 3)
println("Top 3-node structural motifs (out of ", length(mc), " distinct connected patterns):")
for row in mc[1:min(6, length(mc))]
    println("  ", row)
end
```

    Top 3-node structural motifs (out of 10 distinct connected patterns):
      3: A+>B B->A B->C  in 1 diagram, 4 times
      3: A+>B B->A B->C C+>B  in 1 diagram, 3 times
      3: A+>B A->C B->A B->C  in 1 diagram, 2 times
      3: A+>B A+>C B->A  in 1 diagram, 1 time
      3: A+>B A->C  in 1 diagram, 1 time
      3: A+>B A->C B+>C C+>A  in 1 diagram, 1 time

### Qualitative stability and press-perturbation sign indeterminacy

Does the signed feedback graph alone tell a manager whether enhancing
`:OctopusStock` (or mechanically suppressing `:AdultCrabs`) will
decrease `:JuvenileCrabs` and increase `:NativeBivalves`? We test this
with `quasi_sign_stability` and `press_sign_determinacy` across 4,000
random negative-self-regulated interaction matrices compatible with the
CLD sign pattern:

``` julia
rng = Xoshiro(20261128)
qss = quasi_sign_stability(rng, cld; samples = 4000)
psd = press_sign_determinacy(rng, cld; samples = 4000)

println("Quasi sign stability: ", round(qss.fraction; digits = 3),
        " ± ", round(qss.se; digits = 3),
        "  (press sample stability: ", round(psd.stable; digits = 3), ")\n")

println(rpad("Response variable", 19),
        rpad("Press +OctopusStock", 26),
        "Press +AdultCrabs (negate for trapping)")
println("-"^78)
for (i, lbl) in enumerate(psd.labels)
    s_o = psd.sign[i, 1] > 0 ? "+" : (psd.sign[i, 1] < 0 ? "-" : "0")
    s_a = psd.sign[i, 2] > 0 ? "+" : (psd.sign[i, 2] < 0 ? "-" : "0")
    col_o = rpad(string(s_o, "  (det = ", round(psd.determinacy[i, 1]; digits = 3), ")"), 26)
    col_a = string(s_a, "  (det = ", round(psd.determinacy[i, 2]; digits = 3), ")")
    println(rpad(lbl, 19), col_o, col_a)
end
```

    Quasi sign stability: 0.77 ± 0.007  (press sample stability: 0.782)

    Response variable  Press +OctopusStock       Press +AdultCrabs (negate for trapping)
    ------------------------------------------------------------------------------
    OctopusStock       +  (det = 0.916)          +  (det = 1.0)
    AdultCrabs         -  (det = 1.0)            +  (det = 1.0)
    JuvenileCrabs      -  (det = 0.734)          -  (det = 0.741)
    CrabRecruitment    -  (det = 1.0)            +  (det = 1.0)
    OctopusShelter     -  (det = 0.916)          -  (det = 1.0)
    AlternativePrey    -  (det = 0.916)          -  (det = 1.0)
    NativeBivalves     +  (det = 0.693)          -  (det = 0.702)

The qualitative matrix result makes the empirical problem concrete:

- Almost **23%** of parameterisations compatible with the signed arrows
  are locally unstable because of the reinforcing crab-recruitment cycle
  coupled to cannibalism.
- Among stable communities, a positive press on `:OctopusStock` lowers
  `:AdultCrabs` unambiguously (`determinacy = 1.000`), **but fails to
  determine the sign of `:JuvenileCrabs` (`determinacy = 0.734`; 26.6%
  sign flips) or `:NativeBivalves` (`determinacy = 0.693`; 30.7% net
  bivalve-loss flips!)**.
- Pressing `:AdultCrabs` negatively (adult-biased trapping) shows the
  same qualitative indeterminacy on `:JuvenileCrabs` (`0.741`) and
  `:NativeBivalves` (`0.702`), directly reflecting the Seadrift Hydra
  rebound ([Grosholz et al. 2021](#ref-Grosholz2021)).

Qualitative causal arrows alone cannot sign the net conservation outcome
of octopus biocontrol; we need an explicit probabilistic decision model.

## Part 2: Exact-rational qualitative evidence-synthesis influence diagram

We now construct an exact-rational (`Rational{Int}` /
`Rational{BigInt}`) influence diagram in `InfluenceDiagrams.jl` encoding
four binary ecological uncertainties, five candidate monitoring signals,
seven management options, two ecological consequence nodes, and three
explicit conservation/welfare objectives:

- **Latent ecological states** (priors reflecting the review’s evidence
  asymmetry):
  1.  `:HabitatOverlap` (`:low` = 11/20, `:high` = 9/20) — whether crabs
      and octopuses co-occur rather than crabs sheltering in warm
      brackish lagoons or sandy refuges ([Garside et al.
      2015](#ref-Garside2015); [Livore et
      al. 2025](#ref-Livore2025);
      [Arechavala-Lopez et al.
      2019](#ref-ArechavalaLopez2019)).
  2.  `:RecruitmentOpenness` (`:closed` = 3/10, `:open` = 7/10) —
      whether coastal Adriatic larval advection continuously replenishes
      local sites ([Marchessaux et al. 2023](#ref-Marchessaux2023);
      [Shauer et al.
      2026](#ref-Shauer2026)).
  3.  `:HydraRisk` (`:weak` = 1/2, `:strong` = 1/2) — strength of
      adult-on-juvenile cannibalism driving trapping rebounds ([Grosholz
      et al. 2021](#ref-Grosholz2021)).
  4.  `:OctopusEstablishment` (`:low` = 7/10, `:high` = 3/10) — whether
      shelter addition or paralarval stocking yields sustained benthic
      settlement rather than dissipating under Shepherd overcompensation
      ([Roa-Ureta et al.
      2021](#ref-RoaUreta2021); [Zaragoza et
      al. 2026](#ref-Zaragoza2026)).
- **Five monitoring signals** (noisy children of the latent states):
  - `:LagoonSalinityProxy` $\leftarrow$ `:HabitatOverlap` (80%
    accuracy),
  - `:AdriaticPlanktonTow` $\leftarrow$ `:RecruitmentOpenness` (90%
    accuracy),
  - `:JuvenileTrapRatio` $\leftarrow$ `:HydraRisk` (80% accuracy),
  - `:DenPitSurvey` $\leftarrow$ `:OctopusEstablishment` (80% accuracy,
    mirroring Arechavala-Lopez et al.
    ([2019](#ref-ArechavalaLopez2019)) PIT-tag retention monitoring),
  - `:IsotopeDietProxy` $\leftarrow$
    `(:HabitatOverlap, :OctopusEstablishment)` (heavily compressed
    sensitivity reflecting Prado Villegas et
    al. ([2024](#ref-Prado2024))’s $-1.1‰$ $\delta^{15}\text{N}$
    fractionation bias).
- **Seven management actions** (explicit `:no_intervention` baseline
  plus a prospective `:nonnative_introduction` biosecurity stress test):
  `[:no_intervention, :native_mpa_protection, :artificial_dens, :octo_blu_stocking, :targeted_trapping, :integrated_mpa_trapping, :nonnative_introduction]`.
- **Three ecological/welfare utility nodes** (all on `0–100`
  non-monetary scales):
  1.  `:BivalvePreservation(CrabControl, NonTargetImpact)` — preserved
      native clam/mussel bed index,
  2.  `:NativeIntegrity(NonTargetImpact, Management)` — native coastal
      food-web integrity ([Noè et al.
      2018](#ref-Noe2018); [Baba et al.
      2024](#ref-Baba2024)),
  3.  `:WelfareAndEffort(Management)` — inverted aquaculture welfare and
      sustained effort burden ([Powell et
      al. 2022](#ref-Powell2022)).

``` julia
actions = [:no_intervention, :native_mpa_protection, :artificial_dens,
           :octo_blu_stocking, :targeted_trapping, :integrated_mpa_trapping,
           :nonnative_introduction]

id_syn = influence_diagram(
    :HabitatOverlap => [:low, :high],
    :RecruitmentOpenness => [:closed, :open],
    :HydraRisk => [:weak, :strong],
    :OctopusEstablishment => [:low, :high],
    :LagoonSalinityProxy => [:low, :high],
    :AdriaticPlanktonTow => [:closed, :open],
    :JuvenileTrapRatio => [:weak, :strong],
    :DenPitSurvey => [:low, :high],
    :IsotopeDietProxy => [:low, :high],
    :Management => actions,
    :CrabControl => [:rebound, :unchanged, :moderate, :strong],
    :NonTargetImpact => [:low, :moderate, :severe];
    mechanisms = [
        :HabitatOverlap => Symbol[],
        :RecruitmentOpenness => Symbol[],
        :HydraRisk => Symbol[],
        :OctopusEstablishment => Symbol[],
        :LagoonSalinityProxy => :HabitatOverlap,
        :AdriaticPlanktonTow => :RecruitmentOpenness,
        :JuvenileTrapRatio => :HydraRisk,
        :DenPitSurvey => :OctopusEstablishment,
        :IsotopeDietProxy => (:HabitatOverlap, :OctopusEstablishment),
        :CrabControl => (:Management, :HabitatOverlap, :RecruitmentOpenness,
                         :HydraRisk, :OctopusEstablishment),
        :NonTargetImpact => (:Management, :HabitatOverlap, :OctopusEstablishment),
    ],
    decisions = [:Management => [:LagoonSalinityProxy, :AdriaticPlanktonTow,
                                 :JuvenileTrapRatio, :DenPitSurvey, :IsotopeDietProxy]],
    utilities = [
        :BivalvePreservation => (:CrabControl, :NonTargetImpact),
        :NativeIntegrity => (:NonTargetImpact, :Management),
        :WelfareAndEffort => :Management,
    ],
)

validate(id_syn)
to_graphviz(id_syn; states = false)
```

![](10_octopus_crab_evidence_synthesis_files/figure-commonmark/cell-8-output-1.svg)

We now bind exact `Rational{Int}` conditional probability tables and
ecological utility tables. Notice that open coastal recruitment
(`op == 2`) shifts `:CrabControl` downward across every local
intervention — capturing the regional larval supply bottleneck — while
`:HydraRisk` sharply determines whether `:targeted_trapping` suppresses
crabs or triggers a juvenile rebound, and `:HabitatOverlap` governs
whether coastal octopus protection and augmentation can reach lagoonal
crabs:

``` julia
p_overlap = Rational{Int}[11//20, 9//20]
p_open    = Rational{Int}[3//10, 7//10]
p_hydra   = Rational{Int}[1//2, 1//2]
p_estab   = Rational{Int}[7//10, 3//10]

cpt_salinity = Rational{Int}[4//5 1//5; 1//5 4//5]
cpt_plankton = Rational{Int}[9//10 1//10; 1//10 9//10]
cpt_juvtrap  = Rational{Int}[4//5 1//5; 1//5 4//5]
cpt_denpit   = Rational{Int}[4//5 1//5; 1//5 4//5]

cpt_isotope = Array{Rational{Int}}(undef, 2, 2, 2)
for ov in 1:2, es in 1:2
    p_hi = (ov == 2 && es == 2) ? 11//20 :
           (ov == 2 || es == 2) ? 9//20 : 7//20
    cpt_isotope[ov, es, 1] = 1 - p_hi
    cpt_isotope[ov, es, 2] = p_hi
end

# CrabControl CPT: (Management=7, Overlap=2, Openness=2, Hydra=2, Estab=2, Outcome=4)
# Outcomes: [:rebound, :unchanged, :moderate, :strong]
cpt_crab = Array{Rational{Int}}(undef, 7, 2, 2, 2, 2, 4)
for (ai, act) in enumerate(actions), ov in 1:2, op in 1:2, hy in 1:2, es in 1:2
    dist = if act == :no_intervention
        op == 2 ? Rational{Int}[1//20, 9//10, 1//20, 0//1] :
                  Rational{Int}[0//1, 2//5, 1//2, 1//10]
    elseif act == :native_mpa_protection
        if ov == 2
            op == 2 ? Rational{Int}[0//1, 7//20, 1//2, 3//20] :
                      Rational{Int}[0//1, 1//20, 1//4, 7//10]
        else
            op == 2 ? Rational{Int}[0//1, 17//20, 3//20, 0//1] :
                      Rational{Int}[0//1, 1//2, 2//5, 1//10]
        end
    elseif act == :artificial_dens
        if ov == 2 && es == 2
            op == 2 ? Rational{Int}[0//1, 1//4, 9//20, 3//10] :
                      Rational{Int}[0//1, 0//1, 1//5, 4//5]
        elseif ov == 2
            op == 2 ? Rational{Int}[0//1, 13//20, 1//4, 1//10] :
                      Rational{Int}[0//1, 1//5, 1//2, 3//10]
        else
            op == 2 ? Rational{Int}[0//1, 17//20, 1//10, 1//20] :
                      Rational{Int}[0//1, 9//20, 9//20, 1//10]
        end
    elseif act == :octo_blu_stocking
        if ov == 2 && es == 2
            op == 2 ? Rational{Int}[0//1, 1//10, 2//5, 1//2] :
                      Rational{Int}[0//1, 0//1, 1//10, 9//10]
        elseif ov == 2 && es == 1
            op == 2 ? Rational{Int}[0//1, 3//4, 1//5, 1//20] :
                      Rational{Int}[0//1, 3//10, 1//2, 1//5]
        else
            op == 2 ? Rational{Int}[0//1, 17//20, 1//10, 1//20] :
                      Rational{Int}[0//1, 9//20, 9//20, 1//10]
        end
    elseif act == :targeted_trapping
        if hy == 2
            op == 2 ? Rational{Int}[3//5, 7//20, 1//20, 0//1] :
                      Rational{Int}[9//20, 3//10, 1//5, 1//20]
        else
            op == 2 ? Rational{Int}[0//1, 3//10, 1//2, 1//5] :
                      Rational{Int}[0//1, 1//20, 1//5, 3//4]
        end
    elseif act == :integrated_mpa_trapping
        if hy == 2
            if ov == 2
                op == 2 ? Rational{Int}[1//20, 7//20, 9//20, 3//20] :
                          Rational{Int}[0//1, 1//20, 3//10, 13//20]
            else
                op == 2 ? Rational{Int}[1//5, 11//20, 1//5, 1//20] :
                          Rational{Int}[1//10, 3//10, 9//20, 3//20]
            end
        else
            if ov == 2
                op == 2 ? Rational{Int}[0//1, 1//5, 1//2, 3//10] :
                          Rational{Int}[0//1, 0//1, 3//20, 17//20]
            else
                op == 2 ? Rational{Int}[0//1, 1//4, 1//2, 1//4] :
                          Rational{Int}[0//1, 1//20, 3//20, 4//5]
            end
        end
    else # :nonnative_introduction (unproven efficacy, severe biosecurity hazard)
        if ov == 2 && es == 2
            op == 2 ? Rational{Int}[1//20, 1//2, 3//10, 3//20] :
                      Rational{Int}[0//1, 1//5, 9//20, 7//20]
        else
            op == 2 ? Rational{Int}[1//20, 4//5, 1//10, 1//20] :
                      Rational{Int}[1//20, 11//20, 3//10, 1//10]
        end
    end
    cpt_crab[ai, ov, op, hy, es, :] .= dist
end

cpt_nontarget = Array{Rational{Int}}(undef, 7, 2, 2, 3)
for (ai, act) in enumerate(actions), ov in 1:2, es in 1:2
    dist = if act == :no_intervention
        Rational{Int}[9//10, 1//10, 0//1]
    elseif act == :native_mpa_protection
        Rational{Int}[4//5, 1//5, 0//1]
    elseif act == :artificial_dens
        es == 2 ? Rational{Int}[11//20, 7//20, 1//10] : Rational{Int}[7//10, 1//4, 1//20]
    elseif act == :octo_blu_stocking
        es == 2 ? Rational{Int}[9//20, 2//5, 3//20] : Rational{Int}[3//5, 3//10, 1//10]
    elseif act == :targeted_trapping
        Rational{Int}[4//5, 3//20, 1//20]
    elseif act == :integrated_mpa_trapping
        Rational{Int}[7//10, 1//4, 1//20]
    else # :nonnative_introduction
        es == 2 ? Rational{Int}[1//20, 1//5, 3//4] : Rational{Int}[1//5, 3//10, 1//2]
    end
    cpt_nontarget[ai, ov, es, :] .= dist
end

u_bivalve = Rational{Int}[
     5//1   2//1   0//1;
    32//1  22//1  10//1;
    74//1  58//1  35//1;
   100//1  82//1  50//1;
]

u_integrity = Rational{Int}[
    75//1  95//1  80//1  68//1  74//1  84//1  22//1;
    55//1  78//1  60//1  48//1  54//1  66//1  10//1;
    30//1  50//1  35//1  22//1  28//1  40//1   0//1;
]

u_welfare = Rational{Int}[100//1, 86//1, 74//1, 44//1, 66//1, 50//1, 12//1]

m_base = bind_cpt(InfluenceDiagramModel(id_syn), [
    :HabitatOverlap => p_overlap,
    :RecruitmentOpenness => p_open,
    :HydraRisk => p_hydra,
    :OctopusEstablishment => p_estab,
    :LagoonSalinityProxy => cpt_salinity,
    :AdriaticPlanktonTow => cpt_plankton,
    :JuvenileTrapRatio => cpt_juvtrap,
    :DenPitSurvey => cpt_denpit,
    :IsotopeDietProxy => cpt_isotope,
    :CrabControl => cpt_crab,
    :NonTargetImpact => cpt_nontarget,
])

m_raw = bind_utility(m_base, [
    :BivalvePreservation => u_bivalve,
    :NativeIntegrity => u_integrity,
    :WelfareAndEffort => u_welfare,
])

# Shellfish-priority composite utility: 75% BivalvePreservation, 15% NativeIntegrity, 10% WelfareAndEffort
m_weighted = bind_utility(m_base, [
    :BivalvePreservation => (15//20) .* u_bivalve,
    :NativeIntegrity     => (3//20)  .* u_integrity,
    :WelfareAndEffort    => (2//20)  .* u_welfare,
])
nothing
```

## Part 3: Exact multi-objective Pareto screening (`DecisionAnalysis.jl`)

Calling `DecisionAnalysis.normal_form` on the influence diagram runs
exact `Rational{BigInt}` variable elimination to produce both the
multi-objective payoff tables (`nf_raw.objectives`) and the
single-decision composite problem (`nf_w.problem`) alongside the exact
monitoring `Experiment` (`nf_w.experiment`):

``` julia
state_vars = [:HabitatOverlap, :RecruitmentOpenness, :HydraRisk, :OctopusEstablishment]
nf_raw = normal_form(m_raw; states = state_vars, multi_objective = true,
                     baseline = :no_intervention)
nf_w   = normal_form(m_weighted; states = state_vars, multi_objective = true,
                     baseline = :no_intervention)

println("Payoff scalar type:  ", eltype(nf_raw.problem.payoff.Q))
pf = decide(nf_raw.objectives, nf_raw.problem.belief, ParetoFront())
println("Exact Pareto front:  ", pf.chosen)
println("Dominated options:   ", setdiff(actions, pf.chosen), "\n")

eu_biv = decide(DecisionProblem(nf_raw.objectives.BivalvePreservation, nf_raw.problem.belief),
                MaxExpectedUtility()).scores
eu_int = decide(DecisionProblem(nf_raw.objectives.NativeIntegrity, nf_raw.problem.belief),
                MaxExpectedUtility()).scores
eu_wel = decide(DecisionProblem(nf_raw.objectives.WelfareAndEffort, nf_raw.problem.belief),
                MaxExpectedUtility()).scores
eu_tot = decide(nf_w.problem, MaxExpectedUtility()).scores

println(rpad("Action", 26), rpad("Bivalve", 10), rpad("Integrity", 11),
        rpad("Welfare", 10), rpad("Composite", 11), "Pareto?")
println("-"^76)
for (i, a) in enumerate(actions)
    println(rpad(String(a), 26),
            rpad(round(Float64(eu_biv[i]); digits = 2), 10),
            rpad(round(Float64(eu_int[i]); digits = 2), 11),
            rpad(round(Float64(eu_wel[i]); digits = 2), 10),
            rpad(round(Float64(eu_tot[i]); digits = 2), 11),
            a in pf.chosen ? "yes" : "no")
end
```

    Payoff scalar type:  Rational{BigInt}
    Exact Pareto front:  [:no_intervention, :native_mpa_protection, :integrated_mpa_trapping]
    Dominated options:   [:artificial_dens, :octo_blu_stocking, :targeted_trapping, :nonnative_introduction]

    Action                    Bivalve   Integrity  Welfare   Composite  Pareto?
    ----------------------------------------------------------------------------
    no_intervention           39.75     73.0       100.0     50.77      yes
    native_mpa_protection     53.36     91.6       86.0      62.36      yes
    artificial_dens           47.52     71.47      74.0      53.76      no
    octo_blu_stocking         44.7      56.11      44.0      46.34      no
    targeted_trapping         45.02     68.7       66.0      50.67      no
    integrated_mpa_trapping   61.42     77.3       50.0      62.66      yes
    nonnative_introduction    25.63     6.11       12.0      21.34      no

Three exact screening conclusions emerge immediately:

1.  **`:nonnative_introduction` is strictly Pareto-dominated even by
    `:no_intervention`:** it scores worse on bivalve preservation
    (`25.63` vs. `39.75`), native ecosystem integrity (`6.11`
    vs. `73.00`), and welfare/biosecurity burden (`12.00` vs. `100.00`).
2.  **Stand-alone `:artificial_dens`, `:octo_blu_stocking`, and
    `:targeted_trapping` are Pareto-dominated on prior expectations:**
    `:native_mpa_protection` strictly beats all three on bivalves,
    integrity, and welfare simultaneously once habitat mismatch,
    unproven paralarval survival, and Hydra trapping risk are weighted
    honestly.
3.  **Only three actions form the exact three-objective frontier:**
    `:no_intervention` (maximum welfare/effort score),
    `:native_mpa_protection` (highest native integrity), and
    `:integrated_mpa_trapping` (highest expected bivalve preservation
    and narrow leader on the shellfish-priority composite index: `62.66`
    vs. `62.36`).

## Part 4: Why mutual information does not equal value of information

In ecological Bayesian-network practice, managers often rank monitoring
targets by **mutual information** `I(Target; Variable)` — how strongly a
node reduces entropy in the ecological outcome (`:CrabControl`). Yet an
uncertainty only has positive **value of information (`evppi` /
`evsi`)** if learning it can *change the optimal management action*.

We compare `BayesianNetworkInference.mutual_information` (computed under
the prior-optimal action `:integrated_mpa_trapping`) directly against
exact `Rational{BigInt}` `evppi` for each latent ecological factor and
exact `evsi` for each individual monitoring signal:

``` julia
val_evpi = evpi(nf_w.problem)
println("Exact EVPI (composite utility): ",
        round(Float64(val_evpi); digits = 4), "  (exact = ", val_evpi, ")\n")

st_labels = state_labels(nf_w.problem)
parts = [split(String(s), "_") for s in st_labels]
bm_opt = instantiate(fix_decision(m_weighted, :Management => :integrated_mpa_trapping))

println("Latent ecological factors: Mutual Information vs. Exact EVPPI")
println(rpad("Factor", 24), rpad("MI(CrabControl) [bits]", 25), "Exact EVPPI")
println("-"^62)
for (k, vname) in enumerate(state_vars)
    partition = [Symbol(ps[k]) for ps in parts]
    v_evppi = evppi(nf_w.problem, partition)
    mi_val  = mutual_information(bm_opt, vname, :CrabControl)
    println(rpad(String(vname), 24),
            rpad(round(mi_val; digits = 4), 25),
            round(Float64(v_evppi); digits = 3))
end
```

    Exact EVPI (composite utility): 4.5214  (exact = 723417//160000)

    Latent ecological factors: Mutual Information vs. Exact EVPPI
    Factor                  MI(CrabControl) [bits]   Exact EVPPI
    --------------------------------------------------------------
    HabitatOverlap          0.0412                   2.489
    RecruitmentOpenness     0.1263                   0.0
    HydraRisk               0.127                    3.937
    OctopusEstablishment    0.0                      0.0

``` julia
obs_nodes = [:LagoonSalinityProxy, :AdriaticPlanktonTow, :JuvenileTrapRatio,
             :DenPitSurvey, :IsotopeDietProxy]

evsi_vals = Float64[]
mi_vals   = Float64[]

println("Monitoring signals: Mutual Information vs. Exact EVSI")
println(rpad("Monitoring signal", 24), rpad("MI(CrabControl) [bits]", 25), "Exact EVSI")
println("-"^62)
for obs in obs_nodes
    m_one = m_weighted
    for inf in obs_nodes
        inf == obs && continue
        m_one = without_information(m_one, :Management, inf)
    end
    nf_one = normal_form(m_one; states = state_vars, baseline = :no_intervention)
    v_evsi = Float64(evsi(nf_one.problem, nf_one.experiment))
    mi_val = mutual_information(bm_opt, obs, :CrabControl)
    push!(evsi_vals, v_evsi)
    push!(mi_vals, mi_val)
    println(rpad(String(obs), 24),
            rpad(round(mi_val; digits = 4), 25),
            round(v_evsi; digits = 3))
end

evsi_all = evsi(nf_w.problem, nf_w.experiment)
eu_opt_id = optimize(m_weighted).expected_utility
eu_prior_id = maximum(expected_utility(m_weighted, :Management => a) for a in actions)
println("\nJoint 5-signal exact EVSI:              ", round(Float64(evsi_all); digits = 6))
println("InfluenceDiagrams optimize - prior EU:  ", round(Float64(eu_opt_id - eu_prior_id); digits = 6))
println("Exact cross-package agreement (<1e-12): ",
        isapprox(Float64(evsi_all), Float64(eu_opt_id - eu_prior_id); atol = 1e-12))
```

    Monitoring signals: Mutual Information vs. Exact EVSI
    Monitoring signal       MI(CrabControl) [bits]   Exact EVSI
    --------------------------------------------------------------
    LagoonSalinityProxy     0.0142                   1.433
    AdriaticPlanktonTow     0.0756                   0.0
    JuvenileTrapRatio       0.0408                   2.302
    DenPitSurvey            0.0                      0.0
    IsotopeDietProxy        0.0004                   0.134

    Joint 5-signal exact EVSI:              2.332641
    InfluenceDiagrams optimize - prior EU:  2.332641
    Exact cross-package agreement (<1e-12): true

``` julia
short_obs = ["Salinity\n(Overlap)", "Plankton tow\n(Openness)",
             "Juv. trap ratio\n(Hydra risk)", "Den PIT survey\n(Estab.)",
             "δ15N isotope\n(Biased)"]

p_voi = scatter(mi_vals, evsi_vals;
                ms = 10, color = [:steelblue, :crimson, :teal, :gray55, :darkorange],
                legend = false,
                xlabel = "Mutual information with CrabControl (bits)",
                ylabel = "Exact EVSI (composite utility units)",
                title = "Prediction (MI) vs. decision value (EVSI)",
                xlims = (-0.008, maximum(mi_vals) * 1.28),
                ylims = (-0.25, maximum(evsi_vals) * 1.18))
offsets = [(0.003, 0.14), (-0.014, 0.16), (0.003, -0.18), (0.003, -0.15), (0.003, 0.15)]
for i in eachindex(short_obs)
    annotate!(p_voi, mi_vals[i] + offsets[i][1], evsi_vals[i] + offsets[i][2],
              text(short_obs[i], 7, :left))
end

biv_f = Float64.(eu_biv)
int_f = Float64.(eu_int)
wel_f = Float64.(eu_wel)
in_pf = [a in pf.chosen for a in actions]

p_pf = scatter(biv_f[.!in_pf], int_f[.!in_pf];
               zcolor = wel_f[.!in_pf], clims = (0, 100), c = :viridis,
               ms = 8, marker = :circle, label = "Pareto-dominated",
               xlabel = "Expected BivalvePreservation (0–100)",
               ylabel = "Expected NativeIntegrity (0–100)",
               title = "Exact 3-objective screening (colour = Welfare)",
               colorbar_title = "Welfare",
               xlims = (18, 72), ylims = (0, 104), legend = :bottomright)
scatter!(p_pf, biv_f[in_pf], int_f[in_pf];
         zcolor = wel_f[in_pf], clims = (0, 100), c = :viridis,
         ms = 11, marker = :diamond, markerstrokewidth = 2, markerstrokecolor = :black,
         label = "Exact Pareto front")
lbl_dx = [0.0, -3.5, 0.0, 0.0, 0.0, -4.5, 2.5]
lbl_dy = [5.0, 4.5, 4.8, -5.8, -5.8, 5.2, 5.5]
for (i, a) in enumerate(actions)
    annotate!(p_pf, biv_f[i] + lbl_dx[i], int_f[i] + lbl_dy[i],
              text(String(a), 7, :center))
end

plot(p_voi, p_pf; layout = (1, 2), size = (980, 410), left_margin = 5Plots.mm,
     bottom_margin = 7Plots.mm)
```

![](10_octopus_crab_evidence_synthesis_files/figure-commonmark/cell-13-output-1.svg)

The left panel illustrates a classic decision-theoretic pitfall in
ecological monitoring:

- **`AdriaticPlanktonTow`** (90% accurate measure of regional
  `:RecruitmentOpenness`) has the **highest mutual information** with
  `:CrabControl` (`0.0756 bits` — nearly twice `JuvenileTrapRatio` and
  over five times `LagoonSalinityProxy`), yet **exact EVSI = `0.000`**.
  Regional larval supply strongly predicts *how severe* the crab
  outbreak will be, without changing *which* local action is best on its
  own.
- **`JuvenileTrapRatio`** (`HydraRisk`, `EVSI = 2.302`) and
  **`LagoonSalinityProxy`** (`HabitatOverlap`, `EVSI = 1.433`) dominate
  the value of pre-deployment monitoring because they resolve genuine
  action switches: avoiding adult-biased trapping when cannibalism is
  strong (`HydraRisk = :strong`), and distinguishing coastal
  high-overlap sites (where `:native_mpa_protection` excels) from
  brackish low-overlap lagoons (where offshore octopuses cannot reach
  crabs).
- **`IsotopeDietProxy`** (biased by Prado Villegas
  et al. ([2024](#ref-Prado2024))’s $-1.1‰$ fractionation shift)
  loses over 90% of the decision value of a direct salinity/habitat
  overlap survey (`EVSI = 0.134`).
- **`DenPitSurvey`** (`OctopusEstablishment`) has `EVSI = 0.000` under
  these composite weights because even high establishment cannot
  overcome `:octo_blu_stocking`’s aquaculture welfare penalty relative
  to `:native_mpa_protection` — a threshold explored quantitatively with
  continuous population dynamics in the companion ODE and VOI vignettes.

## Management takeaways

1.  **Qualitative feedback loops cannot sign octopus biocontrol
    outcomes:** with adult cannibalism, delayed spawning, Shepherd
    shelter competition, and non-target predation active, nearly 31% of
    stable parameterisations flip the net effect of adding octopuses on
    native bivalves and 27% flip juvenile crab abundance.
2.  **Prospective non-native octopus introductions fail basic Pareto
    screening:** `:nonnative_introduction` is strictly Pareto-dominated
    even by `:no_intervention`, while `:native_mpa_protection` and
    `:integrated_mpa_trapping` anchor the exact rational frontier
    alongside `:no_intervention`.
3.  **Prioritise monitoring by EVSI, not mutual information:** measuring
    uncontrollable background drivers (`AdriaticPlanktonTow`) maximises
    outcome entropy reduction while yielding zero decision value;
    pre-pilot surveys should instead target action-switching mechanisms
    — juvenile-to-adult trap ratios (Hydra risk) and coastal–lagoon
    habitat overlap — while avoiding uncorrected $\delta^{15}\text{N}$
    diet proxies.

## References

```@raw html
<div id="refs" class="references csl-bib-body hanging-indent" style="margin-top: 0.75em;">
```

```@raw html
<div id="ref-ArechavalaLopez2019" class="csl-entry" style="padding-left: 2em; text-indent: -2em; margin-bottom: 0.75em; overflow-wrap: break-word;">
```

Arechavala-Lopez, Pablo et al. 2019. “Common Octopus Settled in Human-Altered Mediterranean Coastal Waters: From Individual Home Range to Population Dynamics.” *ICES Journal of Marine Science* 76 (2): 585–97. <https://doi.org/10.1093/icesjms/fsy182>.

```@raw html
</div>
```

```@raw html
<div id="ref-Baba2024" class="csl-entry" style="padding-left: 2em; text-indent: -2em; margin-bottom: 0.75em; overflow-wrap: break-word;">
```

Baba, I. et al. 2024. “Real-Case Study of the Moroccan Tri-Trophic Model with Alternative Food.” *International Journal of Computational Biology and Drug Design*, ahead of print. <https://doi.org/10.1504/IJCBDD.2024.142284>.

```@raw html
</div>
```

```@raw html
<div id="ref-Falco2025" class="csl-entry" style="padding-left: 2em; text-indent: -2em; margin-bottom: 0.75em; overflow-wrap: break-word;">
```

Falco, Francesca et al. 2025. “Predation by Native Mediterranean Species on the Invasive Blue Crab.” *Animals* 15: 3566. <https://pmc.ncbi.nlm.nih.gov/articles/PMC12729645/>.

```@raw html
</div>
```

```@raw html
<div id="ref-Fernandez2025" class="csl-entry" style="padding-left: 2em; text-indent: -2em; margin-bottom: 0.75em; overflow-wrap: break-word;">
```

Fernández, Á. et al. 2025. “First Records of Wild *Octopus Vulgaris* Preying on Adult Invasive Blue Crabs.” *Mediterranean Marine Science*. <https://pmc.ncbi.nlm.nih.gov/articles/PMC11806378/>.

```@raw html
</div>
```

```@raw html
<div id="ref-Garside2015" class="csl-entry" style="padding-left: 2em; text-indent: -2em; margin-bottom: 0.75em; overflow-wrap: break-word;">
```

Garside, Christopher J., Tim M. Glasby, Melinda A. Coleman, Brendan P. Kelaher, and Melanie J. Bishop. 2015. “Putative Predators of *Carcinus Maenas* in Eastern Australia.” *Estuaries and Coasts* 38: 1557–68.

```@raw html
</div>
```

```@raw html
<div id="ref-Grosholz2021" class="csl-entry" style="padding-left: 2em; text-indent: -2em; margin-bottom: 0.75em; overflow-wrap: break-word;">
```

Grosholz, Edwin, Gail Ashton, Marko Bradley, et al. 2021. “Stage-Specific Overcompensation, the Hydra Effect, and the Failure to Eradicate an Invasive Predator.” *Proceedings of the National Academy of Sciences* 118 (12): e2003955118. <https://doi.org/10.1073/pnas.2003955118>.

```@raw html
</div>
```

```@raw html
<div id="ref-Livore2025" class="csl-entry" style="padding-left: 2em; text-indent: -2em; margin-bottom: 0.75em; overflow-wrap: break-word;">
```

Livore, Juan Pablo et al. 2025. “Predator-Prey Interaction Between a Native Octopus and an Invasive Crab.” *Estuarine, Coastal and Shelf Science* 319: 109253.

```@raw html
</div>
```

```@raw html
<div id="ref-Marchessaux2023" class="csl-entry" style="padding-left: 2em; text-indent: -2em; margin-bottom: 0.75em; overflow-wrap: break-word;">
```

Marchessaux, Guillaume, Vojsava Gjoni, and Gianluca Sarà. 2023. “Environmental Drivers of Size-Based Population Structure, Sexual Maturity and Fecundity of Invasive Blue Crab in the Mediterranean Sea.” *PLoS ONE* 18 (8): e0289611. <https://doi.org/10.1371/journal.pone.0289611>.

```@raw html
</div>
```

```@raw html
<div id="ref-Noe2018" class="csl-entry" style="padding-left: 2em; text-indent: -2em; margin-bottom: 0.75em; overflow-wrap: break-word;">
```

Noè, S. et al. 2018. “Native Predators Control the Population of an Invasive Crab in No-Take Marine Protected Areas.” *Aquatic Conservation: Marine and Freshwater Ecosystems* 28: 1229–37. <https://doi.org/10.1002/aqc.2921>.

```@raw html
</div>
```

```@raw html
<div id="ref-Powell2022" class="csl-entry" style="padding-left: 2em; text-indent: -2em; margin-bottom: 0.75em; overflow-wrap: break-word;">
```

Powell, J. et al. 2022. “Octopus Aquaculture: Welfare Practices and Challenges.” *Frontiers in Marine Science* 9: 9484201. <https://pmc.ncbi.nlm.nih.gov/articles/PMC9484201/>.

```@raw html
</div>
```

```@raw html
<div id="ref-Prado2024" class="csl-entry" style="padding-left: 2em; text-indent: -2em; margin-bottom: 0.75em; overflow-wrap: break-word;">
```

Prado Villegas, Patricia et al. 2024. *Trophic Role and Predatory Interactions Between Blue Crab and Native Species in Open Waters of the Ebro Delta*. <https://diposit.ub.edu/dspace/handle/2445/222137>.

```@raw html
</div>
```

```@raw html
<div id="ref-RoaUreta2021" class="csl-entry" style="padding-left: 2em; text-indent: -2em; margin-bottom: 0.75em; overflow-wrap: break-word;">
```

Roa-Ureta, Rubén H. et al. 2021. “Estimation of the Spawning Stock and Recruitment Relationship of *Octopus Vulgaris* in Asturias with Generalized Depletion Models.” *ICES Journal of Marine Science* 78 (6): 2256–70. <https://doi.org/10.1093/icesjms/fsab113>.

```@raw html
</div>
```

```@raw html
<div id="ref-Shauer2026" class="csl-entry" style="padding-left: 2em; text-indent: -2em; margin-bottom: 0.75em; overflow-wrap: break-word;">
```

Shauer, M. et al. 2026. “Heterogeneity of Atlantic Blue Crab Invasion Stages and Population Structure in the Adriatic Sea.” *Frontiers in Marine Science* 13: 1852490. <https://doi.org/10.3389/fmars.2026.1852490>.

```@raw html
</div>
```

```@raw html
<div id="ref-Zaragoza2026" class="csl-entry" style="padding-left: 2em; text-indent: -2em; margin-bottom: 0.75em; overflow-wrap: break-word;">
```

Zaragoza, N. et al. 2026. “Life-History Traits of the Common Octopus from the Balearic Islands.” *Fishes* 11 (8): 463. <https://www.mdpi.com/2410-3888/11/8/463>.

```@raw html
</div>
```

```@raw html
</div>
```
