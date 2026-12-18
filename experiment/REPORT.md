# Robustness Report: Financial Sentiment Models

This report follows the experiments in the order they were run. Each stage lists its source commit, what changed against the stage before, the results and the decision that led to the next stage. Section 8 collects the overall conclusions.

## How to Read This Report

| Stage | Date | Commits | What was tested | Section |
|---|---|---|---|---|
| 1. Initial experiment | 2026-11-28 to 11-29 | `2503c5f`, `5fe579d`, `59d1856`, `aa0d6aa` | Baseline (BERT-base) and E1–E4 (FinBERT-pretrain, FinBERT-tone, RoBERTa, DeBERTa-v3), standard CE, 5 PB seeds + 3 TW seeds | 1 |
| 2. Multi-seed grid | 2026-12-04 to 12-05 | `88526e4`, `2ea87d9` | Training rewritten with the Hugging Face Trainer. Standard CE rerun and class-weighted CE (E5) added: 5 models × 2 losses, 80 runs | 2 |
| 3. Label smoothing 0.1 | 2026-12-05 | `077b7d5` | LS 0.1 on all 5 models × 2 losses, single seed 45, 20 runs | 3 |
| 4. Diagnosing the gap | 2026-12-05 | `c748113` | Dataset analysis (label ambiguity, label errors, domain shift) and the plan for stage 5 | 4 |
| 5. Improving DeBERTa-v3 | 2026-12-05 | `78353d0`, `0f7e286` | LS 0.25, agreement-aware LS, Twitter relabelling, LLRD + dropout, seed 45 | 5 |
| 6. Scenario E | 2026-12-05 | `0de8cfa` | Training on PhraseBank + Twitter combined, all 5 models, one fixed recipe, seed 45 | 6 |
| 7. Experiment F | 2026-12-06 | `6ab2f88` | Training only the top encoder layers of DeBERTa-v3 on scenario E | 7 |
| 10. LLM labelers | 2026-12-14 | same commit as Section 11 | Sonnet 5.5, Haiku 5.5 and Gemini as labelers for Alpaca headlines, tested against human labels. Not adopted | 11 |
| 11. Headline datasets | 2026-12-14 to 12-15 | uncommitted (`main_colab.ipynb`) | All 5 models retrained on 4 headline datasets (Mendeley, SEntFiN, Investing.com, Canadian), scenario E recipe, seed 45. Also tested on PB, TW, FiQA and 150 Alpaca headlines (two label versions) | 12 |
| Conclusion | | | What worked, what did not, final recommendation | 8 |

Stages 1–2 report 3–5 seed means. Stages 3–7 use one training seed (45), so differences below about 0.005 in-domain and 0.012 on FiQA are ties.

## Summary

- **Final model:** DeBERTa-v3-base, class-weighted CE, LS 0.1, trained on **PhraseBank + Twitter combined** (scenario E, Section 6). Seed 45: PB test 0.871, TW test 0.875, FiQA ±0.05 0.563, average of the three 0.770. This was the app model until Stage 11.
- **App model after Stage 11 (Section 12.11):** DeBERTa-v3-base trained on four headline datasets. Under the app labelling convention (rule v4, Section 12.8.3) it beats the scenario E model by +0.296 macro-F1 on the 150 Alpaca app headlines and by +0.101 on the headline test, but loses 0.07–0.14 on PhraseBank and Twitter. The volatility results in Section 9 still have to be re-run with it.
- **How the experiments got there:**
  1. **Stages 1–2:** the model ranking is DeBERTa-v3-base ≥ RoBERTa-base > FinBERT-tone ≈ BERT-base ≈ FinBERT-pretrain, and it holds across seeds. Class-weighted CE gives a small but consistent gain, mostly on FiQA. Domain pretraining (FinBERT) does not beat the newer general models.
  2. **Stage 3:** label smoothing 0.1 keeps the ranking and the F1 scores, but does not close the train–val gap.
  3. **Stage 4:** the gap comes mainly from ambiguous PhraseBank labels and Twitter labelling mistakes, not from the models.
  4. **Stage 5:** only agreement-aware label smoothing helped PhraseBank, and only slightly. Nothing improved Twitter. Twitter-trained models transfer better than PhraseBank-trained ones.
  5. **Stage 6:** training on both datasets avoids the cross-dataset collapse. It gives the best average for all 5 models, and for DeBERTa it costs nothing on either in-domain test.
  6. **Stage 7:** freezing lower layers does not help. Full fine-tuning stays.
  7. **Stage 11:** training on headline datasets wins on headlines and loses on PhraseBank and Twitter. On the app headlines, the winner depends on the labelling convention: the E model wins under rule v3, the headline model under rule v4, which the author chose for the app.
- **Still open:** re-run the Section 9 volatility evaluation with the headline DeBERTa, a human check of the v4 labels, and seeds 42 and 43.

## Method

- **Metric:** macro-F1 (proposal primary metric).
- **Average score (4 sets):** mean of the 4 main test results:
  - PhraseBank test (models trained on PhraseBank, scenario A)
  - Twitter test (models trained on Twitter, scenario B)
  - FiQA ±0.05 from the A models
  - FiQA ±0.05 from the B models
- **Average score (8 sets):** the same 4, plus FiQA at thresholds 0 and ±0.10 for both A and B. This is reported as a sensitivity check only, because the three FiQA thresholds use the same texts and would otherwise count FiQA three times.
- **Variance:** sample SD (ddof=1) across seeds for each test set, averaged over the 4 main sets ("Mean SD").
- **Worst:** the lowest of the 4 main test scores.
- **avg3 (Sections 6–7):** mean of PB test, TW test and FiQA ±0.05 macro-F1, all scored by the same model.

## 1. Stage 1: Initial Experiment (Commit `aa0d6aa`)

**Source:** `main.ipynb` at commit `aa0d6aa` (2026-11-29), the first full multi-seed run, before class weights and label smoothing.

- **Recipe:** standard cross-entropy, no label smoothing. All other hyperparameters come from the proposal (LR 2e-5, batch 32, 5 epochs, best val macro-F1 checkpoint).
- **Seeds:** PhraseBank (A) 42–46, Twitter (B) 42–44. Values are mean ± sample SD (ddof=1).
- **Relation to other sections:** the standard-CE runs were repeated at commit `2ea87d9` (Section 2), so the numbers here differ slightly. Example: DeBERTa PB 0.8658 here vs 0.8680 there. All differences are within seed SD, and the model ranking is the same. The progress report PDF (Table 7) uses a 3-seed version of scenario A, so its PB numbers also differ slightly from this table.

### 1.1 Results

| Model | PB test (A) | FiQA ±0.05 (A) | TW test (B) | FiQA ±0.05 (B) |
|---|---|---|---|---|
| BERT-base-uncased | 0.8489 ± 0.0052 | 0.3460 ± 0.0099 | 0.8388 ± 0.0024 | 0.5062 ± 0.0066 |
| FinBERT-pretrain | 0.8503 ± 0.0110 | 0.3582 ± 0.0195 | 0.8282 ± 0.0046 | 0.4902 ± 0.0059 |
| FinBERT-tone | 0.8608 ± 0.0049 | 0.4186 ± 0.0103 | 0.8262 ± 0.0101 | 0.4894 ± 0.0214 |
| RoBERTa-base | **0.8755** ± 0.0053 | 0.4771 ± 0.0083 | 0.8741 ± 0.0064 | 0.5337 ± 0.0214 |
| DeBERTa-v3-base | 0.8658 ± 0.0088 | **0.4883** ± 0.0211 | **0.8768** ± 0.0076 | **0.5689** ± 0.0029 |

**Zero-shot FinBERT-tone** (no fine-tuning): PB 0.7401, TW 0.6876, FiQA ±0.05 0.3917.

**Next:** stage 2 reruns the grid with the Hugging Face Trainer and adds class-weighted CE (E5).

## 2. Stage 2: Multi-Seed Grid, Standard vs Class-Weighted CE (Commit `2ea87d9`)

**Source:** all multi-seed run outputs in `main.ipynb` at commit `2ea87d9`: 5 models × 2 losses × (5 PhraseBank seeds + 3 Twitter seeds) = 80 runs, no label smoothing. The training cells were rewritten with the Hugging Face Trainer in commit `88526e4`, so the standard-CE numbers differ slightly from stage 1. Duplicate seed-42 runs appearing in more than one cell were identical, so they are counted once.

**Outcome:** DeBERTa-v3-base with class-weighted CE is the most robust model. It has the highest macro-F1 averaged over all test sets and the lowest seed variance among the strong models. It is also the configuration that the proposal's selection rule (best validation macro-F1) picks on both PhraseBank and Twitter, so the choice does not rely on test scores.

### 2.1 Overall Ranking

Sorted by the 4-set average. Best value in each column is in bold.

| Model | Loss | PB | TW | FiQA (A) | FiQA (B) | **Avg (4)** | Avg (8) | Worst | **Mean SD** |
|---|---|---|---|---|---|---|---|---|---|
| **DeBERTa-v3-base** | weighted | 0.870 | **0.881** | 0.488 | 0.565 | **0.701** | **0.613** | 0.488 | 0.0070 |
| DeBERTa-v3-base | standard | 0.868 | 0.875 | 0.482 | **0.570** | 0.699 | 0.612 | 0.482 | 0.0070 |
| RoBERTa-base | weighted | 0.867 | 0.871 | **0.491** | 0.553 | 0.696 | 0.609 | **0.491** | 0.0104 |
| RoBERTa-base | standard | **0.877** | 0.877 | 0.477 | 0.540 | 0.693 | 0.600 | 0.477 | 0.0096 |
| FinBERT-tone | weighted | 0.857 | 0.827 | 0.431 | 0.496 | 0.653 | 0.558 | 0.431 | 0.0076 |
| FinBERT-tone | standard | 0.856 | 0.829 | 0.404 | 0.495 | 0.646 | 0.547 | 0.404 | 0.0117 |
| BERT-base-uncased | weighted | 0.844 | 0.842 | 0.358 | 0.517 | 0.640 | 0.537 | 0.358 | **0.0062** |
| BERT-base-uncased | standard | 0.853 | 0.841 | 0.349 | 0.509 | 0.638 | 0.532 | 0.349 | 0.0069 |
| FinBERT-pretrain | weighted | 0.847 | 0.824 | 0.382 | 0.493 | 0.637 | 0.538 | 0.382 | 0.0106 |
| FinBERT-pretrain | standard | 0.846 | 0.832 | 0.344 | 0.488 | 0.628 | 0.523 | 0.344 | 0.0090 |

#### Seed SD per Test Set

Sorted by Mean SD, lowest first.

| Model | Loss | SD PB | SD TW | SD FiQA (A) | SD FiQA (B) | Mean SD |
|---|---|---|---|---|---|---|
| BERT-base-uncased | weighted | 0.0077 | 0.0008 | 0.0087 | 0.0076 | 0.0062 |
| BERT-base-uncased | standard | 0.0101 | 0.0040 | 0.0127 | 0.0008 | 0.0069 |
| DeBERTa-v3-base | standard | 0.0049 | 0.0037 | 0.0150 | 0.0043 | 0.0070 |
| DeBERTa-v3-base | weighted | 0.0067 | 0.0037 | 0.0149 | 0.0026 | 0.0070 |
| FinBERT-tone | weighted | 0.0094 | 0.0023 | 0.0162 | 0.0027 | 0.0076 |
| FinBERT-pretrain | standard | 0.0049 | 0.0064 | 0.0189 | 0.0059 | 0.0090 |
| RoBERTa-base | standard | 0.0107 | 0.0029 | 0.0212 | 0.0038 | 0.0096 |
| RoBERTa-base | weighted | 0.0048 | 0.0060 | 0.0155 | 0.0152 | 0.0104 |
| FinBERT-pretrain | weighted | 0.0101 | 0.0013 | 0.0248 | 0.0064 | 0.0106 |
| FinBERT-tone | standard | 0.0055 | 0.0051 | 0.0244 | 0.0118 | 0.0117 |

### 2.2 Why DeBERTa-v3-base Is the Most Robust

- **Highest average.** It scores 0.701 on the 4-set average and 0.613 on the 8-set average. For the models trained on Twitter, it leads at all three FiQA thresholds.
- **Most stable of the strong models.** Its Mean SD is 0.0070, compared with 0.0096–0.0104 for RoBERTa-base. RoBERTa-base weighted varies a lot on FiQA from the B models (SD 0.0152).
- **Validation agrees.** DeBERTa-v3-base weighted has the highest validation macro-F1 on both PhraseBank (0.877) and Twitter (0.875).
- **Negative class.** It is best or near-best on Negative F1, the most relevant class for risk monitoring: 0.881 on PhraseBank and 0.841 on Twitter. RoBERTa-base standard is slightly higher on PhraseBank (0.895).

### 2.3 Lowest Variance Is Not the Same as Most Robust

BERT-base-uncased weighted has the lowest variance (Mean SD 0.0062), but it ranks 7th of 10 on average. Its FiQA score from the A models is 0.358, the second lowest. It is consistent, but consistently weaker.

Combining the two criteria (rank by average + rank by Mean SD) gives this order:

| Model | Loss | Avg rank | SD rank | Sum |
|---|---|---|---|---|
| DeBERTa-v3-base | weighted | 1 | 4 | 5 |
| DeBERTa-v3-base | standard | 2 | 3 | 5 |
| BERT-base-uncased | weighted | 7 | 1 | 8 |
| FinBERT-tone | weighted | 5 | 5 | 10 |
| BERT-base-uncased | standard | 8 | 2 | 10 |
| RoBERTa-base | weighted | 3 | 8 | 11 |
| RoBERTa-base | standard | 4 | 7 | 11 |
| FinBERT-tone | standard | 6 | 10 | 16 |
| FinBERT-pretrain | standard | 10 | 6 | 16 |
| FinBERT-pretrain | weighted | 9 | 9 | 18 |

#### Per-Seed Score (Seeds 42–44, Shared by Both Scenarios)

This is the 4-set average computed per seed, which shows the spread of the overall score itself.

| Model | Loss | Mean | SD | Min | Max |
|---|---|---|---|---|---|
| DeBERTa-v3-base | weighted | 0.6995 | 0.0057 | 0.6938 | 0.7053 |
| DeBERTa-v3-base | standard | 0.6983 | 0.0052 | 0.6929 | 0.7033 |
| RoBERTa-base | standard | 0.6935 | 0.0053 | 0.6875 | 0.6974 |
| RoBERTa-base | weighted | 0.6927 | 0.0022 | 0.6910 | 0.6951 |
| FinBERT-tone | weighted | 0.6532 | 0.0027 | 0.6510 | 0.6562 |
| FinBERT-tone | standard | 0.6449 | 0.0091 | 0.6345 | 0.6513 |
| FinBERT-pretrain | weighted | 0.6398 | 0.0040 | 0.6352 | 0.6422 |
| BERT-base-uncased | weighted | 0.6395 | 0.0006 | 0.6390 | 0.6401 |
| BERT-base-uncased | standard | 0.6384 | 0.0064 | 0.6312 | 0.6433 |
| FinBERT-pretrain | standard | 0.6276 | 0.0089 | 0.6198 | 0.6373 |

### 2.4 Class-Weighted vs Standard Cross-Entropy

- **Average.** Weighted CE raises the 4-set average for all 5 models, by +0.002 to +0.009. Most of the gain comes from FiQA; FinBERT-pretrain gains +0.038 on FiQA from the A models.
- **Variance.** Weighted CE lowers variance for FinBERT-tone (0.0117 → 0.0076) and BERT-base-uncased, but slightly raises it for RoBERTa-base and FinBERT-pretrain.
- **Effect size.** For DeBERTa-v3-base and RoBERTa-base the gain is smaller than one seed SD, so describe it as "slightly helps", not a clear improvement.
- **Validation-selected loss** (proposal rule, best validation macro-F1 per model):

| Model | A (PhraseBank) | B (Twitter) |
|---|---|---|
| BERT-base-uncased | standard (0.845) | weighted (0.830) |
| DeBERTa-v3-base | weighted (0.877) | weighted (0.875) |
| FinBERT-pretrain | standard (0.834) | standard (0.834) |
| FinBERT-tone | standard (0.848) | standard (0.837) |
| RoBERTa-base | standard (0.867) | weighted (0.863) |

### 2.5 DeBERTa-v3-base vs RoBERTa-base

The two are close. DeBERTa-v3-base leads by about 0.005–0.008, roughly one seed SD, and the per-seed ranges barely overlap (DeBERTa-v3-base 0.693–0.705, RoBERTa-base 0.688–0.697). RoBERTa-base is better on the PhraseBank test itself (0.877 vs 0.870). DeBERTa-v3-base's lead comes from Twitter and from generalising Twitter to FiQA.

**Conclusion:** DeBERTa-v3-base is the most robust model overall. RoBERTa-base is a close second and the best in-domain on PhraseBank.

### 2.6 FiQA Threshold Sensitivity

| Model | Loss | A ±0.05 | A 0 | A ±0.10 | B ±0.05 | B 0 | B ±0.10 |
|---|---|---|---|---|---|---|---|
| BERT-base-uncased | standard | 0.349 | 0.321 | 0.376 | 0.509 | 0.466 | 0.541 |
| BERT-base-uncased | weighted | 0.358 | 0.331 | 0.384 | 0.517 | 0.475 | 0.549 |
| DeBERTa-v3-base | standard | 0.482 | 0.449 | 0.511 | 0.570 | 0.524 | 0.614 |
| DeBERTa-v3-base | weighted | 0.488 | 0.451 | 0.521 | 0.565 | 0.523 | 0.607 |
| FinBERT-pretrain | standard | 0.344 | 0.319 | 0.374 | 0.488 | 0.455 | 0.525 |
| FinBERT-pretrain | weighted | 0.382 | 0.355 | 0.413 | 0.493 | 0.460 | 0.532 |
| FinBERT-tone | standard | 0.404 | 0.373 | 0.431 | 0.495 | 0.457 | 0.532 |
| FinBERT-tone | weighted | 0.431 | 0.396 | 0.459 | 0.496 | 0.459 | 0.536 |
| RoBERTa-base | standard | 0.477 | 0.444 | 0.506 | 0.540 | 0.498 | 0.580 |
| RoBERTa-base | weighted | 0.491 | 0.461 | 0.521 | 0.553 | 0.511 | 0.593 |

The model ranking is the same at every threshold. Scores rise as the threshold widens (0 → ±0.05 → ±0.10), because the Neutral class becomes less tiny.

### 2.7 Domain Pretraining (Research Question 1)

FinBERT-tone beats BERT-base-uncased on FiQA from the A models (0.431 vs 0.358 weighted), so domain pretraining helps out-of-domain transfer from PhraseBank. FinBERT-pretrain is roughly level with BERT-base-uncased. Neither FinBERT variant beats the newer general models (DeBERTa-v3-base, RoBERTa-base) on any test set.

### 2.8 Overfitting Analysis

Source: the per-epoch Trainer tables for all 80 runs. Train metrics are measured on the full train set in eval mode (dropout off) after each epoch. The selected checkpoint is the epoch with the best val macro-F1.

Metrics:

- **F1 gap @best:** train macro-F1 minus val macro-F1 at the selected epoch. This is the overfitting of the model that is actually used.
- **F1 gap @last:** the same gap at epoch 5.
- **Val loss rise:** final val loss minus the lowest val loss. A positive value means val loss climbed back up while train loss kept falling.
- **Loss comparisons:** loss values are only comparable within the same loss type. Weighted CE inflates the loss scale, especially on Twitter.

#### 2.8.1 Train–Validation Gap

Values are pooled: the mean of the PhraseBank and Twitter means. Rows are sorted by F1 gap at the best epoch.

| Model | Loss | Train F1 (ep 5) | F1 gap @best | F1 gap @last | Val loss rise | Best epoch | Min val-loss epoch |
|---|---|---|---|---|---|---|---|
| RoBERTa-base | weighted | 0.968 | **0.095** | 0.109 | **0.088** | 3.9 | 2.4 |
| DeBERTa-v3-base | weighted | 0.975 | 0.098 | **0.100** | 0.098 | 4.8 | 2.1 |
| DeBERTa-v3-base | standard | 0.979 | 0.105 | 0.114 | 0.110 | 4.3 | 2.6 |
| RoBERTa-base | standard | 0.980 | 0.107 | 0.118 | 0.098 | 4.3 | 2.4 |
| BERT-base-uncased | weighted | 0.975 | 0.137 | 0.138 | 0.114 | 4.8 | 2.6 |
| BERT-base-uncased | standard | 0.986 | 0.138 | 0.155 | 0.114 | 4.0 | 2.3 |
| FinBERT-pretrain | standard | 0.991 | 0.142 | 0.161 | 0.152 | 3.8 | 2.1 |
| FinBERT-tone | standard | **0.997** | 0.147 | 0.158 | 0.203 | 4.2 | 1.8 |
| FinBERT-pretrain | weighted | 0.983 | 0.151 | 0.154 | 0.185 | 4.6 | 2.1 |
| FinBERT-tone | weighted | 0.994 | 0.153 | 0.156 | 0.237 | 4.6 | 1.9 |

F1 gap at the best epoch, by scenario:

| Model | Loss | PhraseBank | Twitter |
|---|---|---|---|
| BERT-base-uncased | standard | 0.135 | 0.142 |
| BERT-base-uncased | weighted | 0.126 | 0.149 |
| DeBERTa-v3-base | standard | 0.100 | 0.111 |
| DeBERTa-v3-base | weighted | **0.094** | 0.103 |
| FinBERT-pretrain | standard | 0.144 | 0.140 |
| FinBERT-pretrain | weighted | 0.146 | 0.155 |
| FinBERT-tone | standard | 0.135 | 0.159 |
| FinBERT-tone | weighted | 0.147 | 0.159 |
| RoBERTa-base | standard | 0.101 | 0.114 |
| RoBERTa-base | weighted | 0.104 | **0.087** |

Findings:

- **Every model overfits the training set.** Train macro-F1 reaches 0.97–0.997 by epoch 5, while val macro-F1 stays around 0.83–0.88. This is expected when fine-tuning 110M+ parameter models on 3.4k (PhraseBank) and 8.5k (Twitter) samples.
- **DeBERTa-v3-base and RoBERTa-base overfit least.** Their F1 gap is about 0.10, compared with about 0.14–0.15 for BERT-base and both FinBERT variants. The two FinBERT models memorise the training data fastest: FinBERT-tone reaches 0.997 train F1, its val loss bottoms out earliest (epoch 1.8), and its val loss climbs back the most (0.20–0.24).
- **Val loss and val F1 disagree on when to stop.** Val loss reaches its minimum around epoch 2, but val macro-F1 keeps improving until epoch 4–5 in most runs. The model keeps getting more decisions right while becoming overconfident on the ones it gets wrong. Selecting by val F1 is correct for classification, but the selected checkpoints have higher val loss, so their probabilities are less well calibrated. This matters for research questions 2–3, where those probabilities become the volatility signal. Temperature scaling, or comparing against the checkpoint with the lowest val loss, should be considered there.
- **Overfitting is worse on Twitter than on PhraseBank** for most models (larger F1 gap and val loss rise), even though Twitter has more data. Short, noisy tweets are easier to memorise than to generalise from.
- **Class-weighted CE slightly reduces the gap for DeBERTa-v3-base, RoBERTa-base (on Twitter) and BERT-base (on PhraseBank).** It slightly increases the gap for both FinBERT variants. Weighted runs also select later epochs: the best epoch is 5 in 26 of 40 weighted runs, compared with 19 of 40 standard runs. Their val F1 is often still rising at the 5-epoch cap.

#### 2.8.2 Validation–Test Gap (In-Domain)

Val-test gap is val macro-F1 at the best epoch minus in-domain test macro-F1.

| Model | Loss | Val − Test |
|---|---|---|
| BERT-base-uncased | standard | −0.012 |
| BERT-base-uncased | weighted | −0.005 |
| DeBERTa-v3-base | standard | −0.004 |
| DeBERTa-v3-base | weighted | +0.000 |
| FinBERT-pretrain | standard | −0.005 |
| FinBERT-pretrain | weighted | −0.005 |
| FinBERT-tone | standard | +0.001 |
| FinBERT-tone | weighted | −0.003 |
| RoBERTa-base | standard | −0.012 |
| RoBERTa-base | weighted | −0.007 |

All values are within ±0.017 for each scenario, and most are slightly negative (the test score is at or above val). **There is no sign of overfitting to the validation set** through checkpoint selection, so the in-domain test scores are trustworthy estimates.

#### 2.8.3 In-Distribution vs Out-of-Distribution Gap

- **ID−OOD gap:** in-domain test macro-F1 minus FiQA ±0.05 macro-F1.
- **Retention:** FiQA F1 divided by in-domain F1, i.e. the share of in-domain performance that survives the domain shift.

| Model | Loss | Gap (PB→FiQA) | Retention (PB) | Gap (TW→FiQA) | Retention (TW) | **Gap (avg)** | **Retention (avg)** |
|---|---|---|---|---|---|---|---|
| DeBERTa-v3-base | standard | 0.386 | 0.556 | **0.305** | **0.651** | **0.346** | **0.603** |
| RoBERTa-base | weighted | **0.376** | **0.567** | 0.318 | 0.634 | 0.347 | 0.601 |
| DeBERTa-v3-base | weighted | 0.383 | 0.560 | 0.316 | 0.641 | 0.350 | 0.601 |
| RoBERTa-base | standard | 0.400 | 0.544 | 0.337 | 0.615 | 0.369 | 0.580 |
| FinBERT-tone | weighted | 0.426 | 0.503 | 0.331 | 0.600 | 0.379 | 0.551 |
| FinBERT-tone | standard | 0.452 | 0.472 | 0.334 | 0.597 | 0.393 | 0.534 |
| FinBERT-pretrain | weighted | 0.465 | 0.451 | 0.331 | 0.598 | 0.398 | 0.525 |
| BERT-base-uncased | weighted | 0.486 | 0.425 | 0.324 | 0.615 | 0.405 | 0.520 |
| BERT-base-uncased | standard | 0.504 | 0.409 | 0.333 | 0.605 | 0.418 | 0.507 |
| FinBERT-pretrain | standard | 0.502 | 0.407 | 0.344 | 0.587 | 0.423 | 0.497 |

Findings:

- **The domain shift is far larger than the train–val gap.** Every model loses 0.30–0.50 macro-F1 on FiQA, compared with a train–val gap of about 0.10–0.15. The main robustness problem is out-of-domain generalisation, not in-domain overfitting.
- **DeBERTa-v3-base and RoBERTa-base generalise best.** They keep about 60% of their in-domain performance on FiQA, compared with 50–55% for BERT-base and the FinBERT models.
- **Less in-domain overfitting goes with better OOD transfer.** The models with the smallest train–val gap (DeBERTa, RoBERTa: about 0.10) also have the smallest ID–OOD gap. The fastest memorisers (FinBERT-pretrain, BERT-base: about 0.14) have the largest.
- **Twitter-trained models transfer better than PhraseBank-trained ones** (retention about 0.59–0.65 vs 0.41–0.57), despite slightly larger in-domain overfitting. Twitter's larger and more varied training set appears to matter more than its in-domain gap. PhraseBank's formal news sentences differ more from FiQA's opinionated microblog and headline text.
- **Class-weighted CE improves retention for all 5 models on PhraseBank** (FinBERT-pretrain +0.045, FinBERT-tone +0.031). FiQA has a very different class balance (63% Positive, 4% Neutral), and weighting stops the model from defaulting to Neutral, the majority class in training.
- **Not all of the OOD gap is overfitting.** Part of it is label shift: FiQA scores are continuous, thresholded into classes, and aspect-based, and Neutral is nearly absent. The FiQA diagnostics in the notebook (polarity-only F1, Neutral rate per |score| bin) separate these effects.

#### 2.8.4 Overfitting Conclusion

DeBERTa-v3-base and RoBERTa-base have the smallest train–val gap (about 0.10), no val-test gap, and the best OOD retention (about 60%). This confirms the robustness ranking in Sections 2.1–2.2. The FinBERT variants overfit the most: they memorise fastest, their val loss climbs back the most, and they keep only about 50–55% of their performance on FiQA.

All models would benefit from attention to calibration if their probabilities are used as a risk signal, because val loss bottoms out around epoch 2 while F1-based selection picks epoch 4–5.

### 2.9 Caveats

- **FiQA drives the variance.** FiQA from the A models has the largest SD for every model (up to 0.025). FiQA's Neutral class is only about 4% of samples at ±0.05, as already noted in the proposal.
- **Twitter has only 3 seeds,** so its SDs are rough estimates. Treat differences below about 0.005 as ties.
- **One fixed data split.** Variance reflects seed only (initialisation and data order), not resampling of the data.
- **Test scores are for reporting.** Model and loss selection follows validation macro-F1, as the proposal specifies.
- **Train metrics in Section 2.8 are in eval mode** (the full train set scored after each epoch with dropout off). They are higher than running training-mode metrics would be, so the absolute train–val gaps are slightly larger than a training-mode measurement would show.
- **Loss values are not comparable across loss types.** Compare val loss rise and loss gaps only between runs with the same loss type.

**Next:** stage 3 adds label smoothing to try to close the train–val gap of about 0.10–0.15.

## 3. Stage 3: Label Smoothing 0.1, Seed 45 (Commit `077b7d5`)

Source: `main.ipynb` at commit `077b7d5`: 5 models × 2 losses × 2 scenarios, training seed 45, label smoothing 0.1 (20 runs). All other settings are unchanged (Section 2). The data split seed stays 42.

**Why seed 45:** in the 80 earlier runs, no seed was consistently better or worse than the others. Each seed's average effect was ±0.004 macro-F1 or less, below the seed SD of about 0.005. Seed 45 was the seed closest to the per-configuration mean on PhraseBank, so it is the most representative single seed. A single seed cannot produce a mean ± SD, so differences below the seed SD from Sections 2.1–2.3 (about 0.005 in-domain and 0.012 on FiQA) are treated as ties.

### 3.1 Ranking (Seed 45, LS 0.1)

| Model | Loss | PB | TW | FiQA (A) | FiQA (B) | **Avg (4)** | Avg (8) | Val A | Val B | Train–val gap |
|---|---|---|---|---|---|---|---|---|---|---|
| **DeBERTa-v3-base** | weighted | 0.870 | 0.874 | **0.518** | **0.565** | **0.707** | **0.623** | 0.869 | **0.870** | **0.099** |
| DeBERTa-v3-base | standard | **0.872** | **0.881** | 0.490 | 0.560 | 0.701 | 0.612 | **0.879** | 0.867 | 0.106 |
| RoBERTa-base | weighted | 0.870 | 0.877 | 0.510 | 0.544 | 0.700 | 0.614 | 0.866 | 0.854 | 0.107 |
| RoBERTa-base | standard | 0.867 | 0.880 | 0.475 | 0.544 | 0.692 | 0.601 | 0.866 | 0.867 | 0.109 |
| FinBERT-tone | weighted | 0.840 | 0.817 | 0.453 | 0.517 | 0.657 | 0.571 | 0.827 | 0.831 | 0.158 |
| FinBERT-pretrain | weighted | 0.851 | 0.819 | 0.391 | 0.519 | 0.645 | 0.550 | 0.822 | 0.833 | 0.153 |
| BERT-base-uncased | weighted | 0.845 | 0.839 | 0.363 | 0.516 | 0.641 | 0.539 | 0.841 | 0.823 | 0.140 |
| FinBERT-tone | standard | 0.866 | 0.830 | 0.369 | 0.480 | 0.636 | 0.530 | 0.844 | 0.845 | 0.151 |
| BERT-base-uncased | standard | 0.833 | 0.844 | 0.347 | 0.493 | 0.629 | 0.524 | 0.843 | 0.842 | 0.141 |
| FinBERT-pretrain | standard | 0.841 | 0.834 | 0.343 | 0.478 | 0.624 | 0.519 | 0.826 | 0.831 | 0.137 |

The train–val gap is the F1 gap at the selected epoch, averaged over PhraseBank and Twitter.

- **The ranking matches the multi-seed result.** DeBERTa-v3-base weighted is first on the 4-set average (0.707 vs 0.701 without LS), on FiQA from both scenarios, and on the train–val gap. DeBERTa-v3-base and RoBERTa-base form the top group again; BERT-base and the two FinBERT variants are 0.04–0.08 lower.
- **Validation agrees on the model, but not on the loss for PhraseBank.** Following the proposal's rule (best val macro-F1 per scenario), DeBERTa-v3-base is the top model on validation in both scenarios. The loss differs: standard CE on PhraseBank (0.879 vs 0.869), weighted on Twitter (0.870 vs 0.867). The Twitter difference is within seed noise. In the multi-seed runs, weighted CE was selected for DeBERTa in both scenarios.

### 3.2 Effect of Label Smoothing 0.1

How the comparison is made:

- **PhraseBank:** LS 0.1 at seed 45 vs no LS at seed 45, so the same seed and a paired comparison.
- **Twitter:** LS 0.1 at seed 45 vs the no-LS mean over seeds 42–44, because seed 45 was not run on Twitter before.

Changes on PhraseBank (seed 45, LS 0.1 minus no LS):

| Model | Loss | Val F1 | Test F1 | FiQA F1 | Train–val gap | Train F1 (ep 5) |
|---|---|---|---|---|---|---|
| BERT-base-uncased | standard | +0.003 | −0.009 | −0.009 | +0.018 | −0.001 |
| BERT-base-uncased | weighted | −0.005 | −0.001 | +0.005 | +0.006 | +0.001 |
| DeBERTa-v3-base | standard | +0.007 | −0.002 | −0.000 | −0.007 | −0.000 |
| DeBERTa-v3-base | weighted | −0.003 | +0.011 | +0.023 | −0.002 | −0.004 |
| FinBERT-pretrain | standard | −0.011 | −0.001 | +0.001 | +0.010 | −0.001 |
| FinBERT-pretrain | weighted | −0.011 | −0.006 | +0.036 | +0.009 | +0.001 |
| FinBERT-tone | standard | −0.007 | +0.009 | −0.042 | +0.005 | −0.001 |
| FinBERT-tone | weighted | −0.028 | −0.022 | +0.049 | +0.021 | −0.007 |
| RoBERTa-base | standard | +0.005 | +0.006 | +0.001 | −0.008 | +0.005 |
| RoBERTa-base | weighted | +0.001 | +0.002 | +0.002 | −0.002 | −0.001 |

Average change over all 10 configurations:

| Scenario | Val F1 | Test F1 | FiQA F1 | Train–val gap | Train F1 (ep 5) | Val-loss rise | Epoch of lowest val loss |
|---|---|---|---|---|---|---|---|
| PhraseBank | −0.005 | −0.001 | +0.007 | +0.005 | −0.001 | 0.070 → **0.013** | 2.6 → 3.4 |
| Twitter | +0.001 | −0.000 | −0.001 | −0.001 | −0.002 | 0.209 → **0.036** | 1.9 → 2.1 |

Findings:

- **LS 0.1 does not change classification performance.** Every average change in val, test and FiQA F1 is within ±0.007, below the seed noise. Each metric improved in about half of the configurations and got worse in the other half, which is what pure chance would produce.
- **LS 0.1 does not close the train–val gap.** Train macro-F1 is unchanged (−0.001 to −0.002 on average) and the gap stays about the same. Label smoothing lowers the model's *confidence*, but F1 only depends on which class has the highest score, so the model still fits the same training labels.
- **There are small model-specific trends.** The gap shrank slightly for DeBERTa-v3-base and RoBERTa-base (−0.002 to −0.008) and grew for BERT-base and both FinBERT variants (+0.005 to +0.021). These changes are smaller than the seed noise.
- **LS 0.1 does change the probabilities.** The val-loss rise after its minimum fell by about 5× (PhraseBank 0.070 → 0.013, Twitter 0.209 → 0.036), and on PhraseBank the lowest val loss moved later (epoch 2.6 → 3.4). Wrong predictions are no longer pushed towards 100% confidence. Part of this reduction may come from smoothing compressing the loss scale (a smoothed loss cannot reach zero), so calibration should be confirmed with a direct calibration metric (Section 4.6). **Update (Section 5.6.3):** direct measurement shows a small calibration gain on PhraseBank but worse calibration on Twitter. This matters for research questions 2–3, where the probabilities become the volatility signal.

### 3.3 Official Test vs All-Agree Subset (PhraseBank, Seed 45)

- **Official:** macro-F1 on the full `50Agree` test set, with a bootstrap 95% CI (1,000 resamples).
- **All-agree:** macro-F1 on the 357 test sentences where every annotator chose the same label.
- **Acc. (<66% agree):** accuracy on the 84 test sentences that appear only in the `50Agree` file.

| Model | Loss | Official, LS 0.1 (95% CI) | Official, no LS | All-agree, LS 0.1 | All-agree, no LS | Acc. (<66% agree), LS 0.1 |
|---|---|---|---|---|---|---|
| DeBERTa-v3-base | standard | 0.872 (0.846–0.896) | 0.874 | **0.975** | 0.964 | 0.583 |
| DeBERTa-v3-base | weighted | 0.870 (0.843–0.895) | 0.860 | 0.964 | 0.959 | 0.595 |
| RoBERTa-base | weighted | 0.870 (0.842–0.896) | 0.868 | 0.969 | 0.964 | 0.619 |
| RoBERTa-base | standard | 0.867 (0.837–0.894) | 0.861 | 0.959 | 0.951 | 0.679 |
| FinBERT-tone | standard | 0.866 (0.835–0.891) | 0.857 | 0.941 | 0.934 | 0.667 |
| FinBERT-pretrain | weighted | 0.851 (0.820–0.877) | 0.857 | 0.937 | 0.934 | 0.607 |
| BERT-base-uncased | weighted | 0.845 (0.813–0.874) | 0.846 | 0.940 | 0.942 | 0.607 |
| FinBERT-pretrain | standard | 0.841 (0.809–0.869) | 0.842 | 0.924 | 0.924 | 0.643 |
| FinBERT-tone | weighted | 0.840 (0.808–0.866) | 0.862 | 0.930 | 0.938 | 0.560 |
| BERT-base-uncased | standard | 0.833 (0.802–0.864) | 0.843 | 0.931 | 0.942 | 0.607 |

- **On sentences where every annotator agreed, the top models are close to perfect** (0.96–0.975 macro-F1). On the most ambiguous sentences, every model stays at 56–68% accuracy, with or without LS. The ceiling comes from label ambiguity in the data (Section 4), not from the models.
- **The official test CIs are about ±0.03 wide.** The top 4 configurations (0.867–0.872) overlap completely, so on PhraseBank alone DeBERTa-v3-base and RoBERTa-base cannot be separated. DeBERTa's lead comes from FiQA and Twitter (Section 3.1).

### 3.4 Conclusion

Label smoothing 0.1 keeps the model ranking and accuracy the same and makes the probabilities less overconfident. However, it does **not** reach the goal of a smaller train–val gap with higher val F1, because train F1 does not drop. Section 4 shows the gap is driven mainly by label noise in the data, so the follow-up experiments in Section 4.6 target the data directly.

## 4. Stage 4: Diagnosing the Gap (Commit `c748113`)

These diagnostics were run on the exact train/val/test splits produced by `main.ipynb` (split seed 42).

### 4.1 What Does Not Cause the Gap

| Check | PhraseBank | Twitter |
|---|---|---|
| Class balance across train/val/test | Identical (12.5 / 59.4 / 28.1% neg/neu/pos) | Identical (15.1 / 64.6 / 20.3%) |
| Imbalance (largest / smallest class) | 4.7 : 1 | 4.3 : 1 |
| Near-duplicate rows in train | 1.0% | 2.6% |
| Near-duplicates with conflicting labels | 0.1% | 0.2% |
| Val / test rows with a near-duplicate in train | 1.5% / 1.0% | 2.8% / 3.3% |
| Truncated at 64 tokens | 1.6–1.9% | 0.04–0.11% |
| Templated text (same first 6 words ≥5×) | 0.6% | 0.8% |

None of these is large enough to explain a train–val gap of 0.10–0.15. Class imbalance is moderate and is already addressed by class-weighted CE.

### 4.2 PhraseBank: Ambiguous Labels (Main Cause)

PhraseBank was labelled by 16 annotators with finance backgrounds, with 5–8 labels per sentence. The released label is the majority vote. The project uses `Sentences_50Agree`, which keeps every sentence where more than 50% of annotators agreed, so it includes borderline sentences the experts split on. An example is *"The company has committed to further expanding the Apollo portfolio."*, labelled positive although neutral is equally defensible.

| Annotator agreement | Share of train | Accuracy on test (5 models, no LS) |
|---|---|---|
| 100% | 46% | **96–98%** |
| 75–99% | 25% | 89–91% |
| 66–74% | 16% | 71–74% |
| >50–65% | 13% | **61–63%** |

- **The models are nearly perfect on clear sentences:** 0.94–0.97 macro-F1 on the all-agree test subset.
- **69% of all test errors fall on sentences with less than 75% agreement,** which make up 28% of the test set.
- **This is how the gap forms.** The models reach 0.97–0.99 train F1 by memorising the labels of ambiguous training sentences. On validation, similar sentences have labels that are close to a coin flip, so val F1 stops at about 0.87.
- **Model consensus points to the same sentences.** Of the 17 test sentences that all 50 runs misclassified with the same alternative label, 16 have less than 75% agreement.

### 4.3 Twitter: Labelling Mistakes

Twitter has no agreement information. Instead, label noise was estimated from model consensus: test tweets that all 30 runs misclassify **and** agree on the same alternative label. This happens for **1.1%** of the test set, which is a lower bound. Examples:

| Tweet | Given label | All models say |
|---|---|---|
| *"$ticker - Margins suffer at Ituran Location in Q3"* | neutral | negative |
| *"Howard Bancorp (NASDAQ:HBMD) Shareholders Have Enjoyed A 54% Share Price Gain"* | neutral | positive |
| *"No, The Fed Won't 'Save The Market' - Here's Why"* | negative | neutral |
| *"Stock Market News: Netflix Climbs on Subscriber Data; Johnson & Johnson Looks Healthy"* | neutral | positive |

The training split very likely contains the same kind of mistakes, which the models memorise.

### 4.4 Small Validation Sets

- **PhraseBank val has only 90 Negative samples,** so a single extra error moves Negative recall by 1.1%.
- **A bootstrap of the PhraseBank test set gives an SD of 0.014 macro-F1** for a fixed set of predictions.
- **Consequence:** differences in val F1 below about 0.01–0.02 are within noise and should not drive decisions from a single seed.

### 4.5 Out-of-Domain Shift (FiQA)

- **Vocabulary:** 37% of FiQA word tokens do not occur in the PhraseBank training data (18% relative to Twitter), compared with 11–14% for the in-domain val and test sets.
- **Class balance:** FiQA's class mix is very different (63% positive, 4% neutral).

Together these explain the weak transfer from PhraseBank to FiQA. This is a domain-shift effect, separate from in-domain overfitting.

### 4.6 Plan for Stage 5

**Goal:** lower train F1 and raise val F1, so the train–val gap closes for the right reason.

**Ground rule:** validation and test sets stay exactly as defined in the proposal. Only the training data and the loss are changed, so all results remain comparable with Sections 2–3.

#### 4.6.1 Options

**Status:** options 1, 4 and 7 have been run; results and decisions are in Section 5.

| # | Option | Applies to | What it does | Effort | Matches proposal? | Decision |
|---|---|---|---|---|---|---|
| 1 | **Higher label smoothing** (0.2) | PB + TW | Stronger cap on confidence for every label. LS 0.1 alone did not lower train F1 (Section 3.2) | Done (`label_smoothing=`) | Addition | ✅ Test |
| 2 | **Fewer epochs** (3 vs 5) | PB + TW | Memorisation happens in epochs 3–5, while the lowest val loss is around epochs 2–3 | One argument; read from existing per-epoch logs | Within "up to 5 epochs" | ✅ Test (no extra runs) |
| 3 | **Agreement-weighted training** | PB | Borderline sentences count less in the loss (e.g. 0.5 at >50–65% agreement up to 1.0 at 100%). All data is kept | Small: agreement is known for every sentence | Addition | ✅ Test (main PB fix) |
| 4 | **Agreement-aware label smoothing** | PB | Smoothing scales with annotator disagreement (more for borderline sentences). Combines 1 and 3 | Small–medium | Addition | ⚪ Optional |
| 5 | **Agreement-filtered training** (≥66% or ≥75%) | PB | Removes the most ambiguous sentences from training only (loses 13–29% of training data) | Small | Addition | ⚪ Alternative to 3 |
| 6 | **Out-of-fold label cleaning** | TW (also PB) | k-fold CV gives every training example a prediction from a model that never saw it. Examples that every fold confidently contradicts are dropped or down-weighted | Medium; reuses the k-fold runs | Addition | ✅ Test (main TW fix) |
| 7 | Manual relabelling of flagged tweets | TW | A person corrects flagged training labels | High, subjective | Hard to defend | ❌ Skip; option 6 automates it |
| 8 | Switch everything to `Sentences_AllAgree` | PB | Clean but small dataset with an easier test set | High: new splits and all runs | ❌ Breaks proposal | ❌ Do not: inflates scores and halves the data (Negative drops to about 300 sentences) |
| 9 | Remove noisy examples from val/test | PB + TW | Makes scores look higher | Small | ❌ | ❌ Never: test-set tampering |

#### 4.6.2 Protocol

1. **Model:** DeBERTa-v3-base, chosen by validation macro-F1 across the multi-seed runs (Sections 2.1–2.2) and confirmed by the seed-45 run (Section 3.1).
2. **Evaluation tool:** stratified 5-fold cross-validation on the train+val data of each dataset, with the test sets (PhraseBank test, Twitter official test, FiQA) held out. Every fold starts from the pretrained weights, uses the held-out fold for best-epoch selection, and uses training seed 45. All configurations use the **same 5 folds**, so the comparison is paired.
3. **Configurations to compare:**
   - **PhraseBank:** baseline (LS 0) · LS 0.1 · LS 0.2 · agreement-weighted (option 3) · optionally agreement-filtered ≥66 (option 5).
   - **Twitter:** baseline (LS 0) · LS 0.1 · LS 0.2. The baseline's out-of-fold predictions produce the label-cleaning list for option 6, which is then run as its own configuration.
   - **Epochs (option 2):** validation is logged every epoch, so epoch-3 and epoch-5 checkpoints are compared within the same runs at no extra cost.
4. **Decision rule:**
   - A configuration is adopted only if its mean CV val macro-F1 beats the baseline by more than the fold-to-fold SD.
   - The train–val gap must also shrink, mainly through lower train F1.
   - Choices are made on CV validation only. The test sets are not consulted.
5. **Final run:** if a configuration is adopted, all models and scenarios are retrained with it on the proposal's fixed split (70:15:15, seed 42), and the test sets are evaluated once.
6. **Calibration:** expected calibration error (ECE) on validation is reported for each configuration, because the probabilities feed research questions 2–3 and LS mainly acts on calibration (Section 3.2).

**Cost:** about 5 folds × 4–5 configurations × 2 datasets ≈ 40–50 runs of one model, which is less than the multi-seed grid in Section 2.

#### 4.6.3 Reporting Additions (No Retraining Needed)

| Addition | Why |
|---|---|
| Macro-F1 on the **all-agree subset** of the PhraseBank test, next to the official score | Separates model quality (0.94–0.97) from label ambiguity |
| **Bootstrap 95% CIs** on test macro-F1 | Test F1 has an SD of about ±0.014, and the CIs show which differences are real |
| Twitter label-noise estimate (**at least 1.1%** of test labels contradicted by every model) as a limitation | Explains part of the Twitter ceiling |
| Note that val F1 differences under about 0.01–0.02 are noise | Prevents decisions based on random variation |
| **Tuning disclosure:** LS and the data-noise options were selected on DeBERTa-v3-base and then applied to all models | This slightly favours that model and should be stated |

#### 4.6.4 Expected Outcome

- **Gap:** options 1–3 and 6 should noticeably shrink the train–val gap, mainly by lowering train F1 from about 0.98.
- **Val F1:** expected to rise only modestly (about +0.005 to +0.02), because the official validation and test sets contain the same ambiguous labels as training.
- **Interpretation:** a smaller gap with stable or slightly higher val F1 would be a valid and honest improvement. Larger gains would show up on the all-agree subset rather than on the official test set.

## 5. Stage 5: Improving DeBERTa-v3-base (Commits `78353d0`, `0f7e286`)

This section tracks every change made after Section 4.6 to reduce overfitting and raise validation macro-F1. Each round lists what changed, why, the results and the decision.

**Fixed for all rounds unless stated otherwise:**

- **Model and loss:** DeBERTa-v3-base, class-weighted cross-entropy.
- **Seeds:** training seed 45, data split seed 42.
- **Optimiser:** AdamW, LR 2e-5, batch 32, weight decay 0.01, 10% linear warmup with linear decay, max length 64.
- **Model selection:** best epoch by validation macro-F1.
- **Data:** validation and test sets are never modified.

**Baseline for comparison:** the Section 3 run (LS 0.1, 5 epochs):

| Dataset | Val F1 | Test F1 | FiQA ±0.05 | Train–val gap |
|---|---|---|---|---|
| PhraseBank | 0.869 | 0.870 | 0.518 | 0.092 |
| Twitter | 0.870 | 0.874 | 0.565 | 0.107 |

### 5.1 Change Log

| Round | Date | Change | Data | Status | Outcome |
|---|---|---|---|---|---|
| 0 | — | LS 0.1 (Section 3) | PB + TW | Done | Baseline |
| 1a | 2026-12-05 | Uniform LS 0.25 (option 1, raised from the planned 0.2) | PB + TW | Done | ❌ Worse on PB. Underconfident models. Reverted to 0.1 |
| 1b | 2026-12-05 | Agreement-aware label smoothing (option 4) | PB | Done | ✅ Best PB result so far. Kept |
| 1c | 2026-12-05 | Manual relabelling of flagged training tweets (option 7), with LS 0.25 | TW | Done | ⚪ Small gain over LS 0.25, ties the baseline. Kept and retested with LS 0.1 in round 2 |
| 2 | 2026-12-05 | 1b / 1c with LS 0.1, plus layer-wise LR decay 0.85, dropout 0.15, up to 10 epochs | PB + TW | Done | ⚪ PB: best in-domain result and smaller gap, but FiQA fell 0.018. Below the adoption bar. ❌ TW: worse on val and test |
| 3 | 2026-12-05 | TW relabel with the exact Section 3 settings (LS 0.1, 5 epochs), completing a 2×2 of LS × relabel | TW | Done | ❌ Relabel: TW test −0.008, val −0.009; FiQA +0.015 through fewer neutral predictions. Not adopted. LS on TW: no F1 benefit, worse calibration (Section 5.6) |

Section 4.6.1 marked option 7 as "skip" in favour of automatic cleaning (option 6). It was run anyway as a one-off manual review, using the out-of-fold step from option 6 to find candidates (Section 5.2).

### 5.2 Round 1: What Was Changed

**1a. Uniform LS 0.25.** `label_smoothing=0.25` for both datasets. It tests whether a stronger cap on confidence lowers train F1 without lowering val F1.

**1b. Agreement-aware LS (PhraseBank).** Each training sentence gets a soft target. Its smoothing ε depends on the strictest agreement file the sentence appears in:

| Agreement | ε | Target on the given label | Share of PB train |
|---|---|---|---|
| 100% | 0.10 | 0.93 | 46.1% |
| 75% | 0.25 | 0.83 | 25.2% |
| 66% | 0.40 | 0.73 | 15.6% |
| 50% | 0.50 | 0.67 | 13.1% |

Mean ε is 0.237, close to 1a's 0.25. So 1a vs 1b compares *where* the smoothing goes, not *how much*.

Each target is the given label with probability 1 − ε, plus ε spread equally over all three classes. The loss is cross-entropy against that distribution, weighted by the class weight of the given label.

**1c. Manual relabelling (Twitter, training split only).**

1. **Finding candidates:** 5-fold out-of-fold predictions on the Twitter training split, using DeBERTa-v3, 3 epochs, LS 0.1 and seed 45. Held-out fold macro-F1 was 0.849–0.886. Tweets whose label the held-out model contradicted with confidence ≥ 0.9 became candidates: 277 tweets (3.3% of training).
2. **Review:** every candidate was read by hand. **129 were relabelled** (1.5% of the 8,447 training tweets). The rest kept their label because they were ambiguous or the model was wrong.

   | From → to | Count |
   |---|---|
   | neutral → positive | 70 |
   | neutral → negative | 49 |
   | positive → neutral | 4 |
   | negative → positive | 3 |
   | positive → negative | 2 |
   | negative → neutral | 1 |

   125 of the new labels match the out-of-fold model. In 4 cases the new label differs from both the old label and the model. These were lowered guidance and price-target cuts, set to negative.
3. **File:** `dataset/TwitterFinancialNews/relabel_train.csv` (text, old label, new label, model label, model confidence). It is applied in the notebook to a copy of the training split as the scenario `B_twitter_relabel`. Twitter validation and test are unchanged.

### 5.3 Round 1: Results

All runs use 5 epochs and dropout 0.1, with no LLRD.

- **Bootstrap Δ** is the paired bootstrap difference in test macro-F1 (2,000 resamples) with its 95% interval.
- **P(>0)** is the share of resamples where the run beats the comparison.
- **ECE** is expected calibration error on the in-domain test set (10 bins).

| Run | Val F1 | Test F1 | FiQA ±0.05 | FiQA 0 | FiQA ±0.10 | Train F1 (best epoch) | Gap | Best epoch | ECE | Test NLL |
|---|---|---|---|---|---|---|---|---|---|---|
| PB, LS 0.1 (baseline) | 0.869 | 0.870 | 0.518 | — | — | 0.960 | 0.092 | — | 0.075 | 0.435 |
| PB, LS 0.25 | 0.862 | 0.857 | 0.494 | 0.465 | 0.522 | 0.942 | 0.081* | 3 | 0.218 | 0.593 |
| **PB, agreement-aware LS** | **0.875** | **0.874** | 0.512 | 0.471 | 0.543 | 0.961 | 0.087 | 5 | **0.052** | **0.366** |
| TW, LS 0.1 (baseline) | 0.870 | 0.874 | 0.565 | — | — | 0.978 | 0.107 | — | 0.123 | 0.459 |
| TW, LS 0.25 | 0.866 | 0.870 | 0.575 | 0.529 | 0.615 | 0.974 | 0.108 | 4 | 0.231 | 0.592 |
| TW, LS 0.25 + relabel | 0.869 | 0.875 | 0.574 | 0.526 | 0.614 | 0.985 | 0.116** | 4 | 0.230 | 0.587 |

\* Lower only because the best epoch moved from 5 to 3. Earlier epochs always have a smaller gap.
\*\* Train F1 is measured on the corrected labels, which are easier to fit. This gap cannot be compared with the other rows.

**Paired comparisons (test macro-F1):**

| Comparison | Bootstrap Δ [95% CI] | P(>0) | Predictions that differ |
|---|---|---|---|
| PB agreement-aware LS − PB LS 0.25 | +0.017 [−0.002, +0.037] | 0.96 | 5.6% |
| PB agreement-aware LS − PB baseline | +0.004 [−0.012, +0.020] | 0.66 | 4.5% |
| PB LS 0.25 − PB baseline | −0.013 [−0.030, +0.002] | 0.04 | 4.4% |
| TW relabel − TW LS 0.25 | +0.004 [−0.004, +0.012] | 0.85 | 3.2% |
| TW relabel − TW baseline | +0.000 [−0.008, +0.008] | 0.53 | 3.0% |
| TW LS 0.25 − TW baseline | −0.004 [−0.012, +0.004] | 0.15 | 3.0% |

**Paired comparisons (FiQA ±0.05 macro-F1):**

| Comparison | Bootstrap Δ [95% CI] | P(>0) |
|---|---|---|
| PB agreement-aware LS − PB LS 0.25 | +0.018 [+0.002, +0.035] | 0.98 |
| PB agreement-aware LS − PB baseline | −0.006 [−0.019, +0.008] | 0.19 |
| TW LS 0.25 − TW baseline | +0.010 [−0.002, +0.021] | 0.95 |
| TW relabel − TW LS 0.25 | −0.001 [−0.013, +0.011] | 0.47 |

**PhraseBank test accuracy by annotator agreement** (test counts: 100% = 357, 75% = 167, 66% = 118, 50% = 84):

| Run | 100% | 75% | 66% | 50% | Macro-F1 on all-agree |
|---|---|---|---|---|---|
| PB baseline (LS 0.1) | 0.975 | 0.928 | 0.703 | 0.595 | 0.964 |
| PB LS 0.25 | 0.961 | 0.916 | 0.703 | 0.619 | 0.943 |
| PB agreement-aware LS | 0.966 | 0.928 | 0.737 | 0.607 | 0.956 |

### 5.4 Round 1: Conclusions

1. **Uniform LS 0.25 is a step back.**
   - **PhraseBank:** test F1 fell 0.013, worse in 96% of resamples. FiQA fell 0.024.
   - **Twitter:** in-domain change was within noise; FiQA rose 0.010, a borderline gain.
   - **Confidence:** average confidence fell to 0.66–0.69 while accuracy stayed at about 0.87–0.89, so calibration error tripled on PB and nearly doubled on TW.
   - **Why:** it lowered train F1 only by also lowering val F1. It smooths the 46% of PhraseBank training sentences on which all annotators agreed, which removes clean signal rather than noise. **Decision:** go back to LS 0.1.
2. **Agreement-aware LS is the best PhraseBank change so far.**
   - **Same smoothing budget as uniform 0.25:** +0.017 test F1 and +0.018 FiQA.
   - **Against the LS 0.1 baseline:** +0.004 test F1, a tie at one seed.
   - **Calibration:** the best of any run (ECE 0.052, NLL 0.366).
   - **Where it helps:** mainly the 66%-agreement sentences (+0.034 accuracy).
   - **Gap:** train F1 did not fall (0.961). Val F1 rose by 0.006 and was still rising at epoch 5, the last epoch.
   - **Decision:** keep it, and test it with more epochs (round 2).
3. **Relabelling works, but the gain is small.**
   - **Size of the gain:** +0.004 over the same run without relabelling. That fits the size of the change: 1.5% of labels changed and 3% of test predictions flipped.
   - **Against the LS 0.1 baseline:** only a tie, because LS 0.25 cost about the same amount as relabelling gained.
   - **Ceiling:** the Twitter test labels are also noisy (at least 1.1%, Section 4.3). That caps how much cleaner training labels can show on this test set.
   - **Decision:** keep it, and retest it on top of LS 0.1.
4. **Single-seed limit:** differences under about 0.005 in-domain and 0.012 on FiQA are ties (Section 3). Only "agreement-aware beats uniform 0.25" and "LS 0.25 is worse than LS 0.1 on PhraseBank" clear that bar.

### 5.5 Round 2: Regularisation

**Goal:** make the model less able to memorise noisy labels, while keeping the best label handling from round 1.

| Run | Label handling | Regularisation |
|---|---|---|
| PB, agreement-aware LS + reg | Agreement-aware soft targets (1b) | LLRD 0.85, dropout 0.15, up to 10 epochs |
| TW, LS 0.1 + relabel + reg | LS 0.1 + relabelled training tweets (1c) | LLRD 0.85, dropout 0.15, up to 10 epochs |

- **Layer-wise LR decay (LLRD) 0.85:** the classifier and the top encoder layer train at 2e-5. Each lower layer trains 15% slower, down to about 2.8e-6 for the embeddings. The lower layers then keep more of their pretrained knowledge instead of fitting the small training sets.
- **Dropout 0.15** (default 0.1), applied to the hidden layers, the attention and the classifier head.
- **Up to 10 epochs:** the round 1 agreement-aware run was still improving at epoch 5. The 10% warmup and linear decay stretch over all 10 epochs, and the best epoch by val macro-F1 is still kept. **This is outside the proposal's 5-epoch budget and must be disclosed.**
- **Confound:** the three changes are tested together. If the round improves, each one has to be removed in turn to find which change matters.

**Decision rule:**

- **Adopt:** if val macro-F1 rises by more than about 0.005 over round 1 (PB 0.875, TW 0.869), confirm with 2 more seeds (42, 43) before retraining all models and scenarios.
- **No gain:** keep round 1's settings and try R-Drop or weight averaging (EMA/SWA) next.

#### 5.5.1 Round 2: Results

| Run | Val F1 | Test F1 | FiQA ±0.05 | FiQA 0 | FiQA ±0.10 | Train F1 (best epoch) | Gap | Best epoch | ECE | Test NLL |
|---|---|---|---|---|---|---|---|---|---|---|
| PB, LS 0.1 (baseline) | 0.869 | 0.870 | **0.518** | — | — | 0.960 | 0.092 | — | 0.075 | 0.435 |
| PB, agreement-aware LS (round 1) | 0.875 | 0.874 | 0.512 | 0.471 | 0.543 | 0.961 | 0.087 | 5 / 5 | **0.052** | 0.366 |
| **PB, agreement-aware LS + reg** | **0.877** | **0.880** | 0.495 | 0.459 | 0.529 | **0.952** | **0.075** | 5 / 10 | 0.070 | **0.341** |
| TW, LS 0.1 (baseline) | **0.870** | 0.874 | 0.565 | — | — | 0.978 | 0.107 | — | 0.123 | 0.459 |
| TW, LS 0.25 + relabel (round 1) | 0.869 | **0.875** | 0.574 | 0.526 | 0.614 | 0.985 | 0.116 | 4 / 5 | 0.230 | 0.587 |
| TW, LS 0.1 + relabel + reg | 0.861 | 0.868 | 0.573 | 0.529 | 0.618 | 0.973 | 0.113 | 9 / 10 | 0.125 | 0.479 |

**Paired bootstrap comparisons** (2,000 resamples):

| Comparison | Test Δ [95% CI] | P(>0) | FiQA ±0.05 Δ [95% CI] | P(>0) |
|---|---|---|---|---|
| PB reg − PB agreement-aware LS (round 1) | +0.006 [−0.011, +0.024] | 0.76 | **−0.018 [−0.032, −0.004]** | 0.01 |
| PB reg − PB baseline | +0.010 [−0.009, +0.029] | 0.84 | **−0.024 [−0.039, −0.009]** | 0.00 |
| TW reg − TW relabel (round 1) | −0.007 [−0.016, +0.003] | 0.09 | −0.000 [−0.014, +0.013] | 0.48 |
| TW reg − TW baseline | −0.006 [−0.016, +0.004] | 0.12 | +0.008 [−0.005, +0.022] | 0.88 |

**PhraseBank test accuracy by agreement (reg run):** 100%: 0.980 · 75%: 0.928 · 66%: 0.737 · 50%: 0.607. Macro-F1 on all-agree: **0.973**, the highest of any run (baseline 0.964; Δ +0.009 [−0.010, +0.029]).

#### 5.5.2 Round 2: Conclusions

1. **PhraseBank: best in-domain result, but FiQA got worse.**
   - **Your goal was met, but only by a small margin:** train F1 fell (0.961 → 0.952) while val F1 rose (0.875 → 0.877), so the gap shrank from 0.087 to 0.075. This is the first change that lowered train F1 without lowering val F1.
   - **Test F1:** 0.880 is the best PhraseBank test score so far. All-agree F1 reached 0.973. Both gains are within single-seed noise.
   - **Validation loss:** stayed flat (0.62–0.65 from epoch 2 to 10) instead of rising. That is the expected effect of dropout and LLRD: less memorisation.
   - **FiQA:** fell by 0.018 against round 1 and 0.024 against the baseline. Both intervals exclude zero, and the drop is larger than the seed SD (0.012). Negative recall on FiQA fell from 0.65 to 0.58, as the model predicted neutral more often. The regularised model fits PhraseBank's style better and transfers less well.
   - **10 epochs were not needed:** the best epoch was 5. The longer schedule still changed training, because with 10 epochs the LR at epoch 5 is higher.
   - **Decision rule (13.5):** the val gain (+0.002) is below the 0.005 bar, so this is **not adopted yet**. Agreement-aware LS without regularisation stays the PhraseBank default until an ablation shows which change caused the in-domain gain and which caused the FiQA loss.
2. **Twitter: regularisation hurt.**
   - **Scores:** val F1 fell by 0.008–0.010, test F1 fell 0.006 (worse in about 90% of resamples), and FiQA did not change.
   - **Learning was slower:** the best epoch was 9 of 10, and val F1 swung by ±0.01 between epochs. LLRD slows learning, and with 8,400 training tweets the model needed almost all 10 epochs.
   - **The gap did not shrink** (0.113 vs 0.107). Train F1 at the best epoch was still 0.973. Twitter's gap comes from label noise and domain style, not from too much capacity.
   - **Calibration** went back to baseline level (ECE 0.125), because LS dropped from 0.25 to 0.1.
   - **Decision: rejected for Twitter.**
3. **Open question (confound):** "LS 0.1 + relabel" without regularisation has never been run. So the effect of relabelling on top of LS 0.1 is still unknown.
4. **Cost:** round 2 roughly doubled training time (PB 534 s vs 265 s; TW 927 s vs 459 s).

#### 5.5.3 Next Steps

| # | Run | Why | Time |
|---|---|---|---|
| 1 | TW, LS 0.1 + relabel, 5 epochs, no reg | Removes the confound in point 3 above. This is the clean test of relabelling | ~8 min |
| 2 | PB, agreement-aware LS + LLRD 0.85 only, 5 epochs | Ablation: does LLRD cause the in-domain gain or the FiQA loss? | ~5 min |
| 3 | PB, agreement-aware LS + dropout 0.15 only, 5 epochs | The same ablation for dropout | ~5 min |
| 4 | Best PB and TW configuration, seeds 42 and 43 | Confirms that the winners beat single-seed noise before retraining all models | ~45 min |

### 5.6 Round 3: Twitter Label Smoothing × Relabelling

**Run:** TW, LS 0.1 + relabel, with **exactly** the Section 3 hyperparameters (weighted CE, 5 epochs, seed 45, dropout 0.1, no LLRD). Together with the earlier runs, this completes a 2×2 design at seed 45: LS 0.1 or 0.25, original or relabelled training labels. The no-LS runs (seeds 42–44, Section 2) are added for the LS-0 level. There is no seed-45 no-LS Twitter run, so that comparison is unpaired.

#### 5.6.1 Results

| Run | Seed | Val F1 | TW test F1 | FiQA ±0.05 | Pred. neutral, TW test (true 65.6%) | Neutral recall, TW | Pred. neutral, FiQA (true 4.4%) | ECE, TW | NLL, TW |
|---|---|---|---|---|---|---|---|---|---|
| Original, no LS | 42 / 43 / 44 | 0.875 (mean) | **0.885 / 0.880 / 0.878** | 0.564 / 0.568 / 0.562 | 62.5% / 61.7% / 62.8% | 0.910 / 0.900 / 0.908 | 34.6% / 32.9% / 35.7% | **0.072 / 0.074 / 0.078** | **0.420 / 0.405 / 0.423** |
| Original, LS 0.1 | 45 | **0.870** | 0.874 | 0.565 | 60.9% | 0.890 | 33.3% | 0.123 | 0.459 |
| Original, LS 0.25 | 45 | 0.866 | 0.870 | 0.575 | 61.0% | 0.888 | 31.8% | 0.231 | 0.592 |
| Relabel, LS 0.1 | 45 | 0.861 | 0.866 | **0.581** | 59.9% | 0.877 | 30.7% | 0.116 | 0.482 |
| Relabel, LS 0.25 | 45 | 0.869 | 0.875 | 0.574 | 60.5% | 0.886 | 31.4% | 0.230 | 0.587 |

FiQA for the Relabel, LS 0.1 run at the other thresholds: 0.537 (threshold 0) and 0.626 (±0.10), the best Twitter-trained results at all three thresholds.

**Paired bootstrap (seed 45, 2,000 resamples):**

| Comparison | TW test Δ [95% CI] | P(>0) | FiQA Δ [95% CI] | P(>0) |
|---|---|---|---|---|
| Relabel − original, at LS 0.1 | −0.008 [−0.016, +0.001] | 0.04 | **+0.015 [+0.004, +0.026]** | 0.99 |
| Relabel − original, at LS 0.25 | +0.004 [−0.004, +0.013] | 0.86 | −0.001 [−0.013, +0.012] | 0.46 |
| LS 0.25 − LS 0.1, original labels | −0.004 [−0.012, +0.004] | 0.14 | +0.009 [−0.002, +0.021] | 0.95 |
| LS 0.25 − LS 0.1, relabelled | +0.008 [+0.001, +0.016] | 0.98 | −0.007 [−0.019, +0.006] | 0.14 |

**Where the relabelled (LS 0.1) and original (LS 0.1) models disagree on the TW test (81 tweets):**

- **Who was right:** the original model was right on 46, the relabelled model on 29, and neither on 6.
- **48 tweets went from neutral to positive or negative.** The test label was neutral for 38 of them.
- **25 tweets went from positive or negative to neutral.** The test label was neutral for 17 of them.

#### 5.6.2 Effect of Relabelling

1. **No in-domain improvement.**
   - **Direction flips with LS:** relabelling changed TW test F1 by −0.008 at LS 0.1 and +0.004 at LS 0.25. The average effect is −0.002, which is noise.
   - **Validation, the proposal's selection rule:** relabelling lost at LS 0.1 (0.861 vs 0.870).
2. **It shifts the model away from neutral.**
   - **Why:** 119 of the 129 relabels were neutral → positive/negative, so the model learned to call more tweets positive or negative.
   - **On the TW test:** it predicts neutral less often (59.9% vs 60.9%) and neutral recall falls (0.890 → 0.877).
   - **On FiQA:** it predicts neutral less often (30.7% vs 33.3%) and polarity accuracy rises (0.643 → 0.669).
3. **This is a trade-off, not a quality gain.**
   - **On the TW test (66% neutral):** labelled the same way as the original training data, so the shift costs F1.
   - **On FiQA (4% neutral):** the shift helps, by +0.015 with a CI excluding zero. This gain appeared at LS 0.1 only, not at LS 0.25.
4. **Some "corrections" may follow a different labelling convention, not fix errors.**
   - **The evidence:** where the two models disagree, the test annotators mostly sided with the original model. 38 of the 48 tweets the relabelled model moved out of neutral are labelled neutral in the test set.
   - **What it suggests:** for tweets such as price-target changes or analyst actions, the dataset consistently uses neutral. Part of the manual review applied a stricter "any directional news is polar" rule. Those labels are not wrong by the dataset's own standard; they are a different labelling convention.
5. **Decision:** relabelling is **not adopted** for Twitter in-domain training. It is a possible lever for out-of-domain transfer only, through a lower neutral rate, and would need more seeds to confirm.

#### 5.6.3 Effect of Label Smoothing on Twitter

1. **0 → 0.1 (unpaired: no-LS seeds 42–44 vs LS 0.1 seed 45):**
   - **TW test F1:** fell from 0.878–0.885 to 0.874, below all three no-LS seeds. That is about 2 seed SDs (SD 0.0037), suggestive but unpaired.
   - **FiQA:** unchanged (0.562–0.568 vs 0.565).
   - **Calibration got worse, not better:** ECE rose from 0.072–0.078 to 0.123 and NLL from 0.405–0.423 to 0.459. The LS 0.1 model is *under*confident (mean confidence 0.85 vs accuracy 0.89).
2. **0.1 → 0.25 (paired, seed 45):**
   - **F1:** the effect changes sign depending on the labels: −0.004 test / +0.009 FiQA with original labels, +0.008 test / −0.007 FiQA with relabelled ones. There is no consistent effect on F1.
   - **Calibration:** it gets worse every time (ECE about 0.23).
3. **Correction to Sections 3.2 and 8:** the claim that "LS 0.1 improves calibration" came from the smaller val-loss rise. Section 3.2 warned that this might come from loss-scale compression. Direct measurement shows:
   - **PhraseBank (paired, seed 45):** a small genuine gain. ECE 0.097 → 0.075 and NLL 0.460 → 0.435. The no-LS PhraseBank models are overconfident (mean confidence 0.96 vs accuracy 0.87–0.88).
   - **Twitter (unpaired):** worse, ECE 0.07 → 0.12.
   - **So:** LS helps calibration only where the model was overconfident.
4. **Decision:** for Twitter, label smoothing has shown no benefit at 0.1 or at 0.25. **No LS** is the provisional Twitter setting. A paired seed-45 no-LS run would confirm it (about 8 min, Section 5.6.4).

#### 5.6.4 Next Steps (Updated)

| # | Run | Why | Time |
|---|---|---|---|
| 1 | TW, original labels, **no LS**, seed 45 | Paired check of 13.6.3: does dropping LS recover TW test F1 (about 0.88) and calibration? | ~8 min |
| 2 | PB, agreement-aware LS + LLRD only, 5 epochs | Ablation from Section 5.5.3 | ~5 min |
| 3 | PB, agreement-aware LS + dropout only, 5 epochs | Ablation from Section 5.5.3 | ~5 min |
| 4 | Combined PB + TW (scenario E) | Twitter rows with the LS setting confirmed by step 1. The bar to beat is the 3-test average of 0.741 (Section 6.1) | ~12 min |
| 5 | Final configuration, seeds 42 and 43 | Confirm before retraining all models | ~45 min |

### 5.7 Code Changes in `main.ipynb`

| Where | Change |
|---|---|
| `SentimentDataset` | Optional `soft=` targets, (n, 3) probability rows, for agreement-aware LS |
| `make_loss` (replaces `weighted_ce`) | Handles hard labels (weighted CE + LS) and soft targets (CE against the target distribution, weighted by the given label's class weight) |
| `load_model(name, dropout=None)` | Sets `hidden_dropout_prob` and `attention_probs_dropout_prob` |
| `llrd_optimizer(model, lr, decay)` | AdamW with one LR per layer depth. No weight decay on biases and LayerNorm. The Trainer adds the warmup/decay schedule on top |
| `run_experiment(..., llrd=None, dropout=None)` | New options. Output names carry `_llrd*`, `_do*` and `_ep*` (when not 5), so no earlier files are overwritten. The test set is chosen from the scenario's test sets, not from its name |
| New scenarios | `A_phrasebank_agreeLS` (PB train + soft targets), `B_twitter_relabel` (TW train with `relabel_train.csv` applied) |
| Experiment section at the end | Setup cell (agreement levels, soft targets, relabelling), runs cell, comparison table (earlier results kept as reference rows), curves |

**Note:** the experiment cells for rounds 1–3 (label noise, regularisation, relabel clean test) were removed from `main.ipynb` after commit `0f7e286` to shorten the notebook. That commit holds their code and outputs; the results are recorded above.

**Saved outputs:**

- **Round 1 models:** `models/deberta-v3-base_{A_phrasebank, A_phrasebank_agreeLS, B_twitter, B_twitter_relabel}_seed45_cw_ls0.25/`
- **Round 2 models:** `models/deberta-v3-base_{A_phrasebank_agreeLS, B_twitter_relabel}_seed45_cw_ls0.1_llrd0.85_do0.15_ep10/`
- **Predictions:** the matching files in `preds/`

Round 1's curves and full classification reports are not kept in the notebook once round 2 is run. The numbers above are the record, and the reference rows in the comparison cell keep them comparable.

### 5.8 Status at the End of Stage 5

| | Val F1 | Test F1 | FiQA ±0.05 | Train F1 | Gap |
|---|---|---|---|---|---|
| **PB, start** (weighted CE, LS 0.1) | 0.869 | 0.870 | 0.518 | 0.960 | 0.092 |
| **PB, best in-domain** (agreement-aware LS + LLRD + dropout) | 0.877 | 0.880 | 0.495 | 0.952 | 0.075 |
| **PB, best balanced** (agreement-aware LS only) | 0.875 | 0.874 | 0.512 | 0.961 | 0.087 |
| **TW, start** (weighted CE, LS 0.1) | 0.870 | 0.874 | 0.565 | 0.978 | 0.107 |
| **TW, best so far** | no change from the start. No-LS runs score higher on TW test (0.878–0.885, seeds 42–44), to be confirmed paired | | | | |

- **PhraseBank:** the gap went down by 0.017 and val F1 up by 0.008. Both moved in the right direction, but the gains are within single-seed noise and still need confirming on more seeds.
- **Twitter:** nothing beat the starting configuration.

### 5.9 Recommendation at the End of Stage 5

- **PhraseBank:** agreement-aware label smoothing, class-weighted CE, 5 epochs.
  - **Add LLRD + dropout only if in-domain accuracy matters more than FiQA transfer.** It lowers FiQA, and FiQA is part of the robustness score used in Sections 2.1–2.2.
- **Twitter:** class-weighted CE, 5 epochs, original labels, no extra regularisation. Provisionally **no label smoothing**, pending the paired seed-45 check (Section 5.6.4, step 1). Relabelling is not used.
- **Before retraining all models:** run the ablations and confirm the winners on seeds 42 and 43 (Section 5.5.3).
- **Disclose in the write-up:** these choices were tuned on DeBERTa-v3-base only (Section 4.6.3).
- **Superseded for the final model by Section 6:** one recipe for all scenarios (weighted CE, LS 0.1), trained on PhraseBank + Twitter combined.

## 6. Stage 6: Scenario E, Training on PhraseBank + Twitter Combined (Commit `0de8cfa`)

### 6.1 Motivation: Trained on PhraseBank or on Twitter?

In-domain test scores (PB 0.870 vs TW 0.874–0.881) cannot answer this alone, because they come from different test sets of different difficulty. The fair comparisons are:

- **FiQA**, which both models are tested on.
- **A cross-dataset check:** each model scored on the *other* dataset's test set. This is new. It uses the saved seed-45 models (weighted CE, LS 0.1) and runs inference only. The in-domain scores it reproduced matched the recorded ones exactly.

| Evidence | Trained on PB | Trained on TW | Better |
|---|---|---|---|
| FiQA ±0.05, multi-seed mean (Section 2.1) | 0.488 | **0.565** | TW (+0.077) |
| FiQA seed SD, multi-seed (Section 2.1) | 0.0149 | **0.0026** | TW (about 6× more stable) |
| In-domain seed SD, multi-seed | 0.0067 | **0.0037** | TW |
| FiQA retention: FiQA F1 / in-domain F1 (Section 2.8.3) | 0.560 | **0.641** | TW |
| FiQA ±0.05, every seed-45 variant (Sections 3, 5) | 0.494–0.518 | **0.565–0.575** | TW in every run |
| FiQA at thresholds 0 and ±0.10 (Section 5) | 0.459–0.471 / 0.522–0.543 | **0.526–0.529 / 0.614–0.618** | TW at every threshold |
| **Cross-dataset test** (seed 45, LS 0.1) | PB → TW test: 0.726 | **TW → PB test: 0.784** | TW |
| Drop from in-domain to the other dataset | −0.144 | **−0.090** | TW |
| Average over PB test, TW test and FiQA (seed 45) | 0.705 | **0.741** | TW (+0.036) |
| Train–val gap at the best epoch (multi-seed, Section 2.8.1) | **0.094** | 0.103 | PB (slightly) |
| Negative recall on FiQA (seed 45) | 0.668 | 0.662 | Tie |

**Conclusion: the Twitter-trained DeBERTa-v3-base is the more robust and better general model.**

- **Every shared test favours it:**
  - FiQA by +0.05 to +0.08, at every threshold, in every run.
  - The other dataset's test set: 0.784 vs 0.726.
  - The average over all three test sets: 0.741 vs 0.705.
- **It is also far more stable across seeds on FiQA** (SD 0.003 vs 0.015).
- **The PhraseBank-trained model overfits slightly less in-domain** (gap 0.094 vs 0.103). It is the specialist for clean, formal financial news, scoring 0.96–0.98 on PhraseBank sentences where every annotator agreed. But it transfers worst: it loses 0.144 macro-F1 on tweets.

**Why:**

- **Data:** Twitter has 2.5× more training data and more varied language: short, informal, many companies and events.
- **Style:** FiQA (microblogs and headlines) is closer in style to Twitter than to PhraseBank's formal news sentences, so part of the FiQA advantage is domain similarity rather than robustness alone. The cross-dataset test does not have that bias, and it still favours Twitter.

**Implications:**

- **For research questions 2–3,** if a single model has to score text from mixed sources, the Twitter-trained model is the safer choice.

### 6.2 Setup

**Source:** `main.ipynb` after the notebook clean-up. One fixed recipe for every model and every scenario, so A, B and E are directly comparable:

- **Recipe:** class-weighted CE, LS 0.1, 5 epochs, seed 45, and all other hyperparameters from the proposal. No extra regularisation.
- **Tests:** every scenario is tested on PB test, TW test and FiQA (3 thresholds). For A and B, the other dataset's test set is the cross-dataset score.
- **Reruns:** the A and B runs reproduce Section 3. DeBERTa A gave 0.8701 / 0.5181, identical. DeBERTa B gave 0.8736 / 0.5657 vs 0.8742 / 0.5650, which is GPU nondeterminism.

**Scenario E data:**

- **Train:** PB train + TW train (11,832; 71% Twitter).
- **Val:** PB val + TW val (1,664; 56% Twitter). The best epoch is chosen on this set.
- **Test:** PB test, TW test and FiQA, reported separately, plus the combined `pbtw_test` (3,114; 77% Twitter).
- **No re-splitting:** each split is only a concatenation, so no test sentence moves into training, and no text appears in more than one split.

**avg3** = mean of PB test, TW test and FiQA ±0.05 macro-F1.

### 6.3 Results (Seed 45)

| Model | Trained on | Val F1* | Gap* | PB test | TW test | PB+TW test | FiQA ±0.05 | FiQA 0 | FiQA ±0.10 | **avg3** |
|---|---|---|---|---|---|---|---|---|---|---|
| BERT-base | A (PB) | 0.841 | 0.127 | 0.845 | 0.618 | — | 0.363 | 0.336 | 0.385 | 0.609 |
| BERT-base | B (TW) | 0.823 | 0.154 | 0.696 | 0.839 | — | 0.516 | 0.476 | 0.554 | 0.684 |
| BERT-base | **E (both)** | 0.829 | 0.146 | 0.829 | 0.833 | 0.832 | 0.523 | 0.484 | 0.557 | **0.728** |
| FinBERT-pretrain | A (PB) | 0.822 | 0.155 | 0.851 | 0.674 | — | 0.391 | 0.361 | 0.421 | 0.638 |
| FinBERT-pretrain | B (TW) | 0.833 | 0.152 | 0.719 | 0.819 | — | 0.519 | 0.484 | 0.554 | 0.685 |
| FinBERT-pretrain | **E (both)** | 0.820 | 0.160 | 0.839 | 0.811 | 0.817 | 0.498 | 0.462 | 0.531 | **0.716** |
| FinBERT-tone | A (PB) | 0.827 | 0.159 | 0.840 | 0.664 | — | 0.453 | 0.424 | 0.481 | 0.652 |
| FinBERT-tone | B (TW) | 0.831 | 0.157 | 0.772 | 0.817 | — | 0.517 | 0.480 | 0.554 | 0.702 |
| FinBERT-tone | **E (both)** | 0.824 | 0.102 | 0.841 | 0.811 | 0.818 | 0.493 | 0.460 | 0.526 | **0.715** |
| RoBERTa-base | A (PB) | 0.866 | 0.099 | 0.870 | 0.700 | — | 0.510 | 0.478 | 0.545 | 0.693 |
| RoBERTa-base | B (TW) | 0.854 | 0.116 | 0.761 | 0.877 | — | 0.544 | 0.501 | 0.584 | 0.727 |
| RoBERTa-base | **E (both)** | 0.864 | 0.109 | **0.872** | 0.865 | 0.866 | 0.562 | 0.519 | 0.602 | **0.766** |
| DeBERTa-v3-base | A (PB) | 0.869 | 0.092 | 0.870 | 0.726 | — | 0.518 | 0.480 | 0.547 | 0.705 |
| DeBERTa-v3-base | B (TW) | 0.871 | 0.107 | 0.786 | 0.874 | — | **0.566** | **0.521** | **0.611** | 0.742 |
| **DeBERTa-v3-base** | **E (both)** | 0.874 | 0.101 | 0.871 | **0.875** | **0.873** | 0.563 | 0.518 | 0.605 | **0.770** |

\* Val F1 and the train–val gap are measured on each scenario's own val set. Compare them within a scenario only, not across A, B and E.

**Paired bootstrap** (test macro-F1, 2,000 resamples):

| Comparison | Δ [95% CI] | P(>0) |
|---|---|---|
| DeBERTa, PB test: E − A | +0.000 [−0.021, +0.022] | 0.52 |
| DeBERTa, TW test: E − B | +0.001 [−0.009, +0.012] | 0.59 |
| DeBERTa, FiQA: E − B | −0.003 [−0.015, +0.009] | 0.32 |
| RoBERTa, PB test: E − A | +0.002 [−0.018, +0.022] | 0.56 |
| RoBERTa, TW test: E − B | **−0.012 [−0.024, −0.001]** | 0.02 |
| RoBERTa, FiQA: E − B | **+0.017 [+0.004, +0.031]** | 0.99 |
| E: DeBERTa − RoBERTa, PB test | −0.001 [−0.021, +0.020] | 0.46 |
| E: DeBERTa − RoBERTa, TW test | +0.010 [−0.003, +0.024] | 0.94 |
| E: DeBERTa − RoBERTa, FiQA | +0.002 [−0.015, +0.020] | 0.56 |

### 6.4 Findings

1. **E has the highest avg3 for all 5 models:** +0.013 to +0.044 over B, and +0.06 to +0.12 over A.
   - **Where the gain comes from:** avoiding the cross-dataset collapse, not better scores on any single test. A models fall to 0.62–0.73 on TW test and B models to 0.70–0.79 on PB test. E models score about 0.81–0.87 on both.
2. **For the strong models, combining costs nothing in-domain.**
   - **DeBERTa:** E matches the PhraseBank specialist on PB test (+0.000) and the Twitter specialist on TW test (+0.001). One model replaces both.
   - **RoBERTa:** a trade-off: TW test −0.012, FiQA +0.017. Both differences are clear.
   - **Weaker models (BERT-base, both FinBERTs):** lose about 0.006–0.016 on each in-domain test. Fitting both text styles at once is harder for them.
3. **Combining did not improve FiQA overall.**
   - **By model, E vs B:** DeBERTa −0.003 (tie), RoBERTa +0.017, BERT +0.007, FinBERT-pretrain −0.021, FinBERT-tone −0.025.
   - **Why:** the FiQA gap is mainly label shift (about 4% neutral) and a format mismatch (about 58% microblog posts), not too little training data.
   - **Supporting evidence:** this fits the zero-training check, where EM prior correction raised FiQA by +0.03–0.04 for the same kind of models.
4. **Model ranking is unchanged:** DeBERTa-v3-base ≥ RoBERTa-base > BERT-base ≈ FinBERT variants.
   - **In E:** DeBERTa and RoBERTa tie on PB test and FiQA. DeBERTa leads on TW test (+0.010, better in 94% of resamples).
5. **Domain pretraining (research question 1) does not help.**
   - **In E:** both FinBERT variants score below plain BERT-base on avg3 (0.716 / 0.715 vs 0.728).
   - **In A and B:** they beat BERT-base only on the out-of-domain test sets.
   - **General-domain models win in every scenario:** RoBERTa and DeBERTa beat both FinBERTs.
6. **Overfitting:** for most models, E's train–val gap lies between A's and B's (DeBERTa 0.092 / 0.107 / 0.101). FinBERT-tone is the exception: its gap fell from about 0.158 to 0.102 in E.

### 6.5 Comparison with the Initial Experiment (Stage 1)

Each initial specialist is compared with the scenario E model of the same architecture: PB test against the A model, TW test and FiQA against the B model.

| Model | PB test: A initial → E | TW test: B initial → E | FiQA ±0.05: B initial → E |
|---|---|---|---|
| BERT-base-uncased | 0.849 → 0.829 (−0.020) | 0.839 → 0.833 (−0.006) | 0.506 → 0.523 (+0.017) |
| FinBERT-pretrain | 0.850 → 0.839 (−0.011) | 0.828 → 0.811 (−0.017) | 0.490 → 0.498 (+0.008) |
| FinBERT-tone | 0.861 → 0.841 (−0.020) | 0.826 → 0.811 (−0.015) | 0.489 → 0.493 (+0.004) |
| RoBERTa-base | 0.876 → 0.872 (−0.004) | 0.874 → 0.865 (−0.009) | 0.534 → 0.562 (+0.028) |
| **DeBERTa-v3-base** | 0.866 → **0.871** (+0.005) | 0.877 → **0.875** (−0.002) | 0.569 → **0.563** (−0.006) |

**Findings:**

1. **DeBERTa E matches both initial specialists.** Every difference is at most 0.006, smaller than the initial seed SD (0.003–0.021). One combined model replaces the PhraseBank model and the Twitter model.
2. **RoBERTa trades a little TW score for FiQA:** TW −0.009, FiQA +0.028. This is the same trade-off as in Section 6.
3. **The weaker models (BERT-base and both FinBERTs) lose 0.006–0.020 in-domain** against their initial specialists. They gain only a little on FiQA (+0.004 to +0.017).
4. **The ranking is unchanged:** DeBERTa-v3-base ≥ RoBERTa-base > FinBERT-tone ≈ BERT-base ≈ FinBERT-pretrain.

**Caveats:**

- **Two changes at once.** The comparison mixes the recipe change (class-weighted CE + label smoothing 0.1) with the data change (PB + TW combined). Use Section 6.3 to separate the data effect, since there A, B and E share one recipe and one seed.
- **Mean vs single run.** The initial results are 3–5 seed means. Scenario E is a single seed (45).

### 6.6 Conclusion

- **Most robust configuration so far:** DeBERTa-v3-base, class-weighted CE, LS 0.1, trained on **PhraseBank + Twitter combined**.
  - **Scores:** avg3 0.770, against 0.742 for the previous best (DeBERTa trained on Twitter), with no loss on either in-domain test.
- **For the app:** `models/deberta-v3-base_E_combined_seed45_cw_ls0.1` is the recommended production model. It scores like the Twitter specialist on headline-style text (the closest match to Finnhub headlines) and also handles formal news sentences.
- **Caveats:**
  - **Single seed:** only the cross-dataset gaps (0.08–0.20) are clearly beyond noise. E vs a specialist on its own test set, and DeBERTa vs RoBERTa, are mostly ties.
  - **Val set:** E's val set is 56% Twitter, so its best-epoch choice leans towards Twitter.
  - **Next step:** confirm on seeds 42 and 43 before the final write-up.

## 7. Stage 7: Experiment F, Training Only the Top Layers (Commit `6ab2f88`)

**Question:** does freezing the lower part of the encoder shrink the train–val gap without losing val macro-F1?

**Source:** the "Experiment F : train certain layers only" cells at the end of `main.ipynb`.

**Setup:** DeBERTa-v3-base on scenario E (PB + TW), with the scenario E recipe (class-weighted CE, LS 0.1, LR 2e-5, batch 32, 5 epochs, seed 45). Only the trainable layers change. Frozen parameters get `requires_grad=False` (`freeze_bottom` in the Training cell). For DeBERTa, the relative-position embeddings and their LayerNorm are frozen together with the embeddings.

| Run | Frozen | Trained | Trainable params |
|---|---|---|---|
| F0 | nothing (scenario E run, Section 6) | everything | 184.4M |
| F1 | embeddings | layers 0–11 + head | 85.6M |
| F2 | embeddings + layers 0–3 | layers 4–11 + head | 57.3M |
| F3 | embeddings + layers 0–7 | layers 8–11 + head | 28.9M |
| F4 | whole encoder | head only (LR 1e-3) | 0.6M |

The embeddings alone hold about 98M of DeBERTa-v3-base's 184M parameters (its 128k-token vocabulary), so F1 already halves the trainable parameters.

**Decision rule (set before the runs):** adopt a run only if, against F0, val macro-F1 drops by no more than 0.005, the gap shrinks through lower train F1, and FiQA ±0.05 drops by no more than 0.012.

**Saved outputs:** `models/deberta-v3-base_E_combined_seed45_cw_ls0.1_fz{0,4,8}` and `..._fzall_lr0.001`, plus the matching `preds/` files. The scenario E model is not overwritten.

### 7.1 Results (Seed 45)

| Run | Train F1* | Val F1* | Gap* | PB test | TW test | FiQA ±0.05 | FiQA 0 | FiQA ±0.10 | avg3 | Train time |
|---|---|---|---|---|---|---|---|---|---|---|
| F0 (full fine-tuning) | 0.975 | **0.874** | 0.101 | **0.871** | **0.875** | 0.563 | 0.518 | 0.605 | 0.770 | 842 s |
| F1 (freeze embeddings) | 0.974 | 0.863 | 0.111 | 0.867 | 0.871 | **0.583** | **0.539** | **0.618** | **0.774** | 724 s |
| F2 (+ layers 0–3) | 0.955 | 0.865 | 0.090 | 0.863 | 0.862 | 0.567 | 0.529 | 0.607 | 0.764 | 618 s |
| F3 (+ layers 0–7) | 0.897 | 0.840 | 0.058 | 0.832 | 0.837 | 0.561 | 0.525 | 0.606 | 0.743 | 488 s |
| F4 (head only) | 0.519 | 0.506 | 0.013 | 0.520 | 0.529 | 0.437 | 0.414 | 0.449 | 0.496 | 372 s |

\* At the selected epoch (best val macro-F1), on the combined E val set. The best epoch was 5 for every run. F0's train F1 is val F1 + gap from Section 6.3, which reports those two values.

Change against F0:

| Run | Val F1 | Gap | Train F1 | PB test | TW test | FiQA ±0.05 | avg3 | Adopt? |
|---|---|---|---|---|---|---|---|---|
| F1 | −0.011 | +0.010 | −0.001 | −0.004 | −0.004 | **+0.020** | +0.004 | ❌ val drop, gap grew |
| F2 | −0.009 | −0.011 | −0.020 | −0.008 | −0.013 | +0.004 | −0.006 | ❌ val drop |
| F3 | −0.034 | −0.043 | −0.078 | −0.039 | −0.038 | −0.002 | −0.027 | ❌ val and test drop |
| F4 | −0.368 | −0.088 | −0.456 | −0.351 | −0.346 | −0.126 | −0.274 | ❌ underfits |

### 7.2 Findings

1. **No run meets the decision rule.** Every run loses more than 0.005 val macro-F1, so full fine-tuning (F0) stays the default.
2. **The gap shrinks only when the model gets worse.** F2 and F3 lower train F1 and the gap (0.101 → 0.090 → 0.058), but val F1 and both in-domain tests fall with it. F4's gap of 0.013 just means the head-only model fits neither set. This is the same pattern as uniform LS 0.25 (Section 5.4): a smaller gap is not an improvement when val F1 falls too.
3. **Freezing the embeddings alone does not reduce overfitting.** F1 keeps train F1 at 0.974 and its gap grows (0.111). The fine-tuned embeddings matter for this data, which fits the round 2 result that slowing the lower layers (LLRD) cost FiQA and tweet performance (Section 5.5).
4. **FiQA is the only place freezing helps, and only in F1.** FiQA ±0.05 rose by 0.020, and by 0.021 / 0.013 at the other thresholds, above the single-seed noise of about 0.012. Keeping the pretrained embeddings appears to transfer slightly better to unseen text, but it costs 0.004 on each in-domain test and 0.011 on val. avg3 rises by 0.004, which is within noise. This needs more seeds before it counts as a finding.
5. **The gap's lower bound is set by the labels, not by capacity.** Restricting capacity (F2, F3) lowers train F1 faster than it changes val F1, which is what Section 8.4 predicts: the remaining gap comes from ambiguous labels the validation set shares.
6. **Training was 14–56% faster** (724 s → 372 s vs 842 s). Freezing saves only the backward pass of frozen layers; the forward pass and the per-epoch train-set evaluation still run through all 12 layers.

### 7.3 Caveats

- **Single seed (45):** differences under about 0.005 in-domain and 0.012 on FiQA are ties.
- **No paired bootstrap yet:** the comparison cell compares point estimates only.
- **Fixed 5-epoch budget:** val F1 was still rising at epoch 5 for F2, F3 and F4. Frozen models learn more slowly, so a longer schedule could narrow their val gap to F0, at the cost of breaking the proposal's 5-epoch budget. F4 also used a different LR (1e-3), so it is a lower bound rather than a tuned head-only baseline.

### 7.4 Conclusion

Training only the top layers does not reach the goal of a smaller gap with stable val F1. Full fine-tuning stays the recommended configuration, and the scenario E model remains the app model. The F1 FiQA gain (+0.020) is the one lead worth confirming on seeds 42 and 43, as a possible trade-off for out-of-domain use.

## 8. Overall Conclusion

This section summarises all stages (Sections 1–7). The goal was to reduce overfitting (a smaller train–val gap, ideally with lower train F1) and raise validation macro-F1.

All results from Section 3 onwards come from a single seed (45), so differences under about 0.005 in-domain and 0.012 on FiQA are ties.

### Key Takeaways

1. **Twitter: nothing improved the model**, including LS 0.1 and 0.25, relabelling, and LLRD + dropout.
   - **Not because the models were already solid.** Twitter models overfit *more* than PhraseBank models (train–val gap 0.103–0.113 vs about 0.09, Section 2.8.1).
   - **Their scores are capped by the labels.** The Twitter val and test sets have their own label noise and a fixed convention: analyst actions and price-target changes count as neutral. No training change can push past that ceiling.
   - **Relabelling showed this directly:** following a different convention lowered the Twitter test score (Section 5.6.2).
2. **PhraseBank: agreement-aware label smoothing gave a small gain.**
   - **Size:** a tie with LS 0.1 (+0.004 test, +0.006 val), but clearly better than uniform LS 0.25 (+0.017), and the best-calibrated model.
   - **Why it worked:** PhraseBank's label noise is *measured*, through annotator agreement, so it could be targeted. Twitter has no equivalent signal. This reflects the data, not weak PhraseBank models.
3. **Class-weighted CE is the most consistent change**, though small and mainly out-of-domain (Section 2.4).
   - **Every model:** it raised the 4-set average for all 5 models (+0.002 to +0.009) and FiQA retention for all 5 PhraseBank-trained models.
   - **Why:** it stops the models defaulting to neutral, the majority training class, which is nearly absent in FiQA.
   - **Limits:** the in-domain effect is within noise, and on PhraseBank, standard CE had the higher val F1 for 4 of 5 models (DeBERTa was the exception).
   - **Best-tested change:** it is the only change tested across all models and multiple seeds. Everything else was DeBERTa at seed 45 only.
4. **Twitter-trained models generalize better and are more stable.**
   - **Generalization:** better FiQA transfer for *every* model (retention 0.59–0.65 vs 0.41–0.57, Section 2.8.3) and a better cross-dataset score for DeBERTa (0.784 vs 0.726, Section 6.1).
   - **Stability:** lower seed variance in-domain and on FiQA for most models.
   - **Despite more overfitting:** they generalize better even though their in-domain gap is larger.
   - **Cause not settled:** the reason could be dataset quality, the 2.5× larger size, or FiQA being closer to tweets in style. The cross-dataset test removes the style bias, but it was run for DeBERTa at seed 45 only.

### 8.1 Summary Table (DeBERTa-v3-base unless stated otherwise)

| Change | Section | Val F1 | Train–val gap | FiQA | Calibration | Verdict |
|---|---|---|---|---|---|---|
| Class-weighted CE | 2.4 | Slightly up (selected on val for DeBERTa in both scenarios) | No clear change | +0.002 to +0.009 avg (all models) | — | ✅ **Worked, small gain.** Kept |
| Label smoothing 0.1 | 3, 5.6 | PB: no change (±0.007). TW: −0.007 test vs no LS (unpaired) | No change | No change | PB: slightly better (ECE 0.097 → 0.075). TW: worse (ECE 0.07 → 0.12) | ⚪ **PB: small calibration gain. TW: no benefit** |
| Label smoothing 0.25 | 5.3 | PB −0.007, TW −0.005 | PB smaller only because the best epoch moved earlier | PB −0.024 | Underconfident, calibration error 2–3× worse | ❌ **Did not work.** Reverted |
| Agreement-aware label smoothing (PB) | 5.3 | +0.006 | 0.092 → 0.087 | −0.006 (tie) | Best of all runs (ECE 0.052) | ✅ **Worked.** Best label-noise fix for PhraseBank |
| Manual relabelling, 1.5% of TW train | 5.3, 5.6 | LS 0.1: −0.009 (test −0.008). LS 0.25: +0.003 (test +0.004) | Not comparable (cleaner labels are easier to fit) | LS 0.1: **+0.015**. LS 0.25: −0.001 | No change | ❌ **No in-domain gain.** Shifts predictions away from neutral, which helps FiQA but costs TW test |
| LLRD 0.85 + dropout 0.15 + 10 epochs (PB) | 5.5 | +0.002 (0.877) | **0.087 → 0.075, with train F1 down** | **−0.018** | Slightly worse ECE, best NLL | ⚪ **Partly worked.** Best in-domain and smallest gap, but costs FiQA |
| LLRD 0.85 + dropout 0.15 + 10 epochs (TW) | 5.5 | −0.008 | No change (0.113) | No change | — | ❌ **Did not work.** Rejected |
| Training up to 10 epochs | 5.5 | — | — | — | — | ❌ **Not needed.** PB peaked at epoch 5; TW only needed the epochs because LLRD slowed learning |
| Training on PB + TW combined (scenario E, all models) | 6 | Measured on a different val set, not comparable | Between the A and B models | DeBERTa −0.003 vs the TW model (tie) | — | ✅ **Worked.** Best avg3 for all 5 models; for DeBERTa no in-domain loss. Final model |
| Training only the top layers (scenario E) | 7 | −0.009 to −0.034 | Smaller only when val F1 also fell (0.101 → 0.090 / 0.058); larger with frozen embeddings (0.111) | +0.020 with frozen embeddings only; otherwise ±0.004 | — | ❌ **Did not work.** Full fine-tuning stays |

### 8.2 What Worked

1. **Handling label noise where it actually is.** Agreement-aware smoothing gives low-agreement sentences softer targets and all-agree sentences sharp ones. With the same total amount of smoothing it beat uniform smoothing by +0.017 test F1 and +0.018 FiQA. It also gave the best-calibrated model. This was the most effective change, because it targets the main cause of the gap: ambiguous PhraseBank labels (Section 4.2).
2. **Light label smoothing (0.1) on PhraseBank, for calibration.** It does not change F1 or the gap, but it slightly improves calibration on PhraseBank (ECE 0.097 → 0.075, NLL 0.460 → 0.435, paired), where the unsmoothed model is overconfident. It does **not** help on Twitter (Section 5.6.3).
3. **Regularisation on PhraseBank, for in-domain performance.** LLRD + dropout was the only change that lowered train F1 (0.961 → 0.952) while raising val F1, giving the smallest PhraseBank gap (0.075). Test F1 reached 0.880 and all-agree F1 0.973, the best so far. Validation loss stayed flat instead of rising.
4. **Class-weighted CE.** A small but consistent gain on the 4-set average, mostly from FiQA.

### 8.3 What Did Not Work

1. **Stronger uniform smoothing (0.25).** It lowers train F1 only by also lowering val F1, because it blurs the 46% of PhraseBank training sentences that are clean. It also made the models underconfident.
2. **Regularisation on Twitter.** Val and test F1 fell and the gap did not shrink. With 8,400 tweets, the Twitter gap comes from label noise and style, not from too much capacity, so limiting the model does not help.
3. **More epochs.** No run benefited from going past 5 epochs except where LLRD had slowed learning.
4. **Manual relabelling of Twitter.** Its in-domain effect flipped sign with LS (−0.008 / +0.004). It mainly moved predictions away from neutral. Many of the "corrections" follow a different labelling convention from the dataset's own, which treats analyst actions and price-target changes as neutral. That costs TW test F1 and helps FiQA only.
5. **Label smoothing on Twitter.** No F1 benefit at 0.1 or 0.25, and worse calibration, because the smoothed models are underconfident.
6. **Training only the top layers (Experiment F, Section 7).** Freezing the embeddings and the bottom 0, 4 or 8 encoder layers lost 0.009–0.034 val macro-F1 against full fine-tuning. The gap shrank only when the model got worse (0.101 → 0.058 at 8 frozen layers, with PB and TW test down about 0.04), and freezing the embeddings alone made the gap larger (0.111). The only gain was +0.020 FiQA with frozen embeddings, a single-seed lead that still needs confirming.

### 8.4 Why the Gap Cannot Close Fully

- **PhraseBank:** the top models score 0.96–0.98 macro-F1 on sentences where every annotator agreed, but only 0.60–0.74 accuracy on 50–66% agreement sentences. Those sentences are in the validation and test sets too, and no model can reliably match labels on which the annotators themselves disagreed. A realistic gap is about 0.06–0.08, not 0.
- **Twitter:** some test labels are wrong, so a better model can still score lower.
- **The gap is a symptom, not the target.** A change is only useful if it raises val F1 (or keeps it) while lowering train F1. LS 0.25 lowered the gap and still made the model worse.

### 8.5 Final Recommendation

- **Model:** DeBERTa-v3-base, class-weighted CE, LS 0.1, 5 epochs, full fine-tuning, trained on PhraseBank + Twitter combined (Section 6.6). Saved as `models/deberta-v3-base_E_combined_seed45_cw_ls0.1`.
- **Update (Stage 11):** for the app, Section 12.11 now uses the headline-trained DeBERTa instead, under the app labelling convention (rule v4).
- **Why:** best avg3 (0.770), no loss on either in-domain test against the specialists, and the top model in every stage.
- **Before the final write-up:**
  - Confirm the scenario E model on seeds 42 and 43.
  - Check whether the FiQA gain from freezing the embeddings (+0.020, Section 7) survives more seeds.
- **Disclose in the write-up:** the label-noise and regularisation choices were tuned on DeBERTa-v3-base only (Section 4.6.3), and stages 3–7 are single-seed.

---

## 9. Stage 9: Chronos-2 Zero-Shot Volatility Forecasting

Notebook: `chronos.ipynb` (data, zero-shot walk-forward, bias correction). Variant and HAR experiments: `chronos_scripts/` (see 9.8).

### 9.1 Task and Data

- **Task:** forecast daily volatility sigma for 50 US stocks, horizons h = 1..21 trading days, with Chronos-2 (`amazon/chronos-2`), **no training**.
- **Target:** ln sigma, where sigma = overnight term + Garman-Klass (PLAN 6.6), from yfinance OHLC (`auto_adjust=True`). 149,774 rows, 2015-01-05 to 2026-12-04.
- **Covariates (past-only):** S (confidence-weighted sentiment of the day's headlines, scored by the headline-trained DeBERTa-v3 model `models/deberta-v3-base_headlines_seed45_cw_ls0.1`, Section 12; `s = p_pos - p_neg`, `c = max p`) and ln(1+N) (headline count). Headlines come from the Alpaca News API, filtered by company alias and deduplicated. A news item belongs to trading day t if it was published between 09:00 New York on day t and 09:00 on the next trading day, so the covariates need no extra shift.
- **News coverage:** the Alpaca account only returns news from 2026-04-29 (queries for NVDA in March 2019 and March 2025 return nothing). The app is therefore treated as "born" on 2026-04-29 (`BIRTH`): S = N = 0 before that date, which is the situation the live app is in. 15,142 articles, 75% of ticker-days since `BIRTH` have at least one headline (S on those days: mean 0.446, std 0.465).
- **Walk-forward:** for every trading day d >= `BIRTH` (153 days x 50 stocks), the context is the last 512 rows before d, and h = 1 is day d itself.
- **Split:** tuning = 2026-04-29 to 2026-08-31, test = 2026-09-01 to 2026-12-04. The notebook caps the yfinance download at 2026-12-04 (`end='2026-12-05'`) so the window is fixed: the Alpaca news file stops at 2026-12-06, and any later price rows would have S = N = 0 and would unfairly hurt the covariate versions. Report test numbers only; hyper-parameters (the scale factor k below) are fitted on tuning only.
- **Metric:** QLIKE = r - ln r - 1 with r = sigma^2 / sigma_hat^2 (lower is better). It punishes under-forecasting harder than over-forecasting. QLIKE has no fixed "good" range, so every number is read against the baselines on the same data. Confidence intervals are 95% paired bootstrap over days (days, not rows, are resampled).
- **Baselines:** naive (yesterday's sigma), EWMA (lambda 0.94 on sigma^2), and HAR (log-HAR on 1/5/22-day averages, pooled OLS fitted on data before `BIRTH`).

### 9.2 Raw Zero-Shot Result: Worse Than EWMA

QLIKE averaged over h = 1..21 (`sigma_hat = exp(q50)`):

| Split | naive | EWMA | chronos2 | +S | +S+N |
|---|---|---|---|---|---|
| tuning | 0.776 | **0.403** | 0.466 | 0.478 | 0.476 |
| test | 1.139 | **0.561** | 0.781 | 0.764 | 0.752 |

Chronos-2 beats naive but loses to EWMA in both splits (the difference excludes 0). The 80% interval (q10 to q90) has coverage 0.822, so its spread is well calibrated.

### 9.3 Cause: Scale Bias, and the Fix

Chronos-2 forecasts ln sigma, so `exp(q50)` is a **median**, always below the mean. QLIKE punishes the resulting under-forecast. The mean of sigma_true / sigma_hat is 1.09 on tuning and 1.24 on test for raw Chronos-2, against 0.90 and 1.02 for EWMA.

Two corrections, neither trains the model:
- `_k`: one multiplier on sigma_hat, fitted on **tuning only** (k = 1.21 for `chronos2`), then applied unchanged to test.
- `_ln`: log-normal mean, `exp(q50 + s^2)` with `s = (q90 - q10) / 2.563`, no fitted parameter.

| QLIKE | tuning | test |
|---|---|---|
| EWMA | 0.403 | 0.561 |
| chronos2 (raw) | 0.466 | 0.781 |
| chronos2_ln | 0.386 | 0.552 |
| **chronos2_k** | 0.381 | **0.528** |
| chronos2+s_k | 0.385 | 0.514 |
| chronos2+s+n_k | 0.386 | 0.510 |

`chronos2_k - EWMA` is -0.0295 on test (CI -0.0419 to -0.0190) and -0.0229 on tuning (CI -0.0275 to -0.0185). With one scale factor, zero-shot Chronos-2 beats EWMA by about 6% in both splits. The log-normal version is not significantly better than EWMA on test.

**Covariates S and N change sign between periods.** `+s_k - chronos2_k` is -0.0109 on test (CI -0.0186 to -0.0035, better) but +0.0041 on tuning (CI +0.0020 to +0.0063, worse). `+s+n_k - chronos2_k` is -0.0154 on test (CI -0.0238 to -0.0072, better) and +0.0053 on tuning (CI +0.0029 to +0.0078, worse). All four intervals exclude 0, so the effect is real in each period but has opposite signs. A gain in one period and a loss in the other is not evidence that news helps in general.

### 9.4 How Low Can QLIKE Go?

An "oracle" that sees the neighbouring days (but not the target day itself) and averages their variance reaches only about 0.40 on test (+/-5 to +/-21 days: 0.402 / 0.402 / 0.399; +/-2 days: 0.417; +/-1 day: 0.502). Daily sigma is itself a noisy single-day estimate (std of ln sigma around its local mean is about 0.37), so no forecaster can get near 0, and a target such as 0.1 is not reachable by any model, fine-tuned or not. This is an approximate floor, not a theoretical bound. Blending Chronos-2 with EWMA adds almost nothing (test 0.5215 against 0.5277), so Chronos-2 already contains what EWMA sees.

### 9.5 Variants (Zero-Shot, Same Walk-Forward)

Each variant gets its own k from tuning. Only the test column is a fair comparison (k is optimised on tuning).

| Model | k | tuning | test |
|---|---|---|---|
| EWMA | - | 0.403 | 0.561 |
| HAR | 1.25 | 0.396 | 0.554 |
| chronos2 | 1.21 | 0.381 | 0.528 |
| cross_learning, context 512 | 1.23 | 0.374 | 0.514 |
| context 128 | 1.22 | 0.386 | 0.511 |
| context 256 | 1.23 | 0.382 | 0.500 |
| + SPY sigma (market), context 512 | 1.24 | 0.378 | 0.504 |
| + SPY + S, context 512 | 1.24 | 0.384 | 0.498 |
| + SPY + cross_learning, context 512 | 1.23 | 0.379 | 0.496 |
| + SPY, context 256 | 1.24 | 0.376 | 0.477 |
| **+ SPY + cross_learning, context 256** | 1.28 | 0.380 | **0.468** |

"SPY" is the log sigma of SPY (same formula) added as one more past covariate, which is market-wide volatility.

Paired differences on test (negative = first is better):
- HAR - EWMA: -0.0015 (CI -0.0090 to +0.0064). HAR is not a stronger baseline than EWMA on this data.
- chronos2_k - HAR_k: -0.0280 (CI -0.0401 to -0.0165).
- SPY + cross_learning + context 256 - chronos2_k: -0.0491 (CI -0.0700 to -0.0266).
- SPY + cross_learning + context 256 - EWMA: -0.0786 (CI -0.1073 to -0.0524), about 17% lower.

### 9.6 The Gain Is Concentrated in One Month

QLIKE by month (k from tuning, all h; 2026-04 covers only 29-30 April):

| Month | EWMA | chronos2_k | SPY + cross + ctx256 |
|---|---|---|---|
| 2026-04 | 0.412 | 0.378 | 0.368 |
| 2026-05 | 0.331 | 0.287 | 0.293 |
| 2026-06 | 0.331 | 0.323 | 0.319 |
| 2026-07 | 0.493 | 0.481 | 0.477 |
| 2026-08 | 0.451 | 0.422 | 0.425 |
| 2026-09 | 0.373 | 0.356 | 0.371 |
| **2026-10** | **0.765** | 0.720 | **0.552** |
| 2026-11 | 0.533 | 0.493 | 0.490 |
| 2026-12 | 0.247 | 0.219 | 0.214 |

Outside October the best variant is about the same as plain `chronos2_k`. In October (EWMA 0.765, the worst month) it is 28% below EWMA, most likely because the market-wide covariate helps when volatility rises across many stocks together. This is one episode, so we cannot say it will repeat.

### 9.7 Findings and Recommendation

1. **Raw zero-shot Chronos-2 loses to EWMA** because `exp(q50)` is a median. One scale factor (k about 1.21, fitted on tuning) fixes it, and the result beats EWMA by about 6% in both periods.
2. **The sentiment/news covariates (S, N) are not proven useful.** On the 7 months of Alpaca news they lower QLIKE on test and raise it on tuning (both significant, opposite signs). They are kept by design (see the decision below), not because the data selected them. Longer histories in 9.11 to 9.13 show a small QLIKE gain from S alone in five of six splits (significant in four), and no consistent gain from N on top of S.
3. **A market-wide covariate (SPY sigma), a shorter context (256 days) and `cross_learning` each lower test QLIKE,** and the three together give 0.468, about 17% below EWMA. The gain comes mostly from October 2026.
4. **Tuning cannot separate the variants** (all within 0.006), so the final pick used test information and the test number of the winner is optimistic. The safe statement is that every variant is better than plain `chronos2_k`, which itself beats EWMA and HAR.
5. **No fine-tuning was done.** Zero-shot already beats the baselines, and the QLIKE floor (about 0.40) leaves little room.

**Decision: sentiment stays in the forecast.** The app keeps the PLAN design (news -> S and N -> Chronos-2 covariates). This is a design choice fixed in PLAN before any result, **not** a choice made because the data showed it helps. The evidence is mixed: against `chronos2_k`, `+s_k` and `+s+n_k` are 0.0109 and 0.0154 lower on test, and 0.0041 and 0.0053 higher on tuning (all four significant; see 9.3). The size is about 1 to 3% of QLIKE in either direction, but the report must not claim that news reliably improves volatility forecasts. `+s+n` is better than `+s` on the Alpaca test split and worse in the other splits (9.13), so the PLAN version (S and ln(1+N)) is kept by design.

**Configuration tested:** `amazon/chronos-2`, target ln sigma, past covariates S and ln(1+N), context 512 trading days, horizon 21, `sigma_hat = exp(q50) * k` with **k = 1.22** (`chronos2+s+n`, fitted on tuning; 1.21 for plain `chronos2`). The app itself (PLAN 6.7) uses S only (`chronos2+s`, k = 1.22 fitted on tuning, then re-fitted weekly), because N adds nothing consistent on top of S (9.13). The SPY / cross_learning / context 256 variants of 9.5 are an optional extension, not the baseline: they were selected with test information (see point 4) and their gain comes mostly from one month. If the extra SPY feed is wanted later, it can be added as one more past covariate. k should be re-fitted periodically, because the raw bias changed from 1.09 (tuning) to 1.24 (test). No model weights need saving (zero-shot), but the weights revision should be pinned for reproducibility.

**Consequences for PLAN (done):** PLAN 6.7 now reads `sigma_hat = kappa * q50` (kappa = 1.21 for the version without sentiment; the app version `+s+n` is 1.22; the symbol kappa avoids a clash with the stop-loss multiplier k in PLAN 6.9). The ranges (6.8), stop-loss (6.9) and simulator (6.10) take `sigma_hat` as input, so they widen by about 21% compared with using the raw median. The NVDA example numbers stay valid because the example now starts from the raw median (2.07%) and shows `sigma_hat = 1.21 x 2.07% = 2.5%` (1.22 gives 2.5% as well). Price-range coverage with the corrected sigma_hat is reported in 9.10.

### 9.8 Limitations and Reproducibility

- Only 153 trading days (about 7 months) per stock, one volatility regime; one month (October) drives the best variant's advantage.
- k is fitted on the tuning split, and k and the variant choice are therefore not independent of this data.
- Different news sources for live and research were avoided on purpose (Alpaca for both), but with news available only since 2026-04-29, the covariate context before `BIRTH` is all zeros.
- The few extreme sigma values in test (for example NVDA 2026-11-23 about 29% and AAPL 2026-07-31 about 9%) are large overnight gaps and look like real moves, but were not cross-checked against a second source. Only 3 test rows exceed 15%.
- A random sample of headlines was not audited manually, so some noise from list-type articles ("stocks to watch") and from alias matching (for example `Meta`, `Visa`, `Chase`) may remain in S and N.
- Files: `dataset/chronos/` (`prices_sigma.parquet`, `news_alpaca_raw.parquet`, `dataset.parquet`, `forecasts_zeroshot.parquet`, `forecasts_variants.parquet`, `forecasts_variants2.parquet`); Experiments 1 and 2 add `news_fnspid_raw.parquet`, `news_finnhub_raw.parquet`, `dataset_fnspid.parquet`, `forecasts_fnspid.parquet`, `dataset_app.parquet`, `forecasts_app.parquet`). Their scripts are `fnspid_filter.py`, `finnhub_fetch.py`, `exp_fnspid.py`, `exp_fnspid_ex_covid.py`, `exp_app.py` and `har_sentiment.py` in `chronos_scripts/`. Scripts in `chronos_scripts/`: `variants_1.py` (context 256 and 128, cross_learning, SPY, SPY + S; S comes from the headline-trained model), `variants_2.py` (SPY + context 256, SPY + cross_learning, all three), `eval_variants_1.py` and `eval_variants_2.py` (HAR, per-k QLIKE, bootstrap, monthly breakdown). Run them from `experiment/`. The `eval_variants_*` scripts only read the parquet files above; the `variants_*` scripts need a GPU, the Chronos-2 weights and yfinance (for SPY), but no Alpaca key. The figure `chronos_pred_vs_actual.png` (prediction vs actual, h = 1) is produced by the last cell of `chronos.ipynb`.

### 9.9 Background: How Chronos-2 Works (Architecture, Pretraining, Limits)

Source: Ansari et al., *Chronos-2: From Univariate to Universal Forecasting*, arXiv:2510.15821 (https://arxiv.org/abs/2510.15821). Section numbers below refer to that paper. The paper reports no volatility or QLIKE results, so everything in 9.2 to 9.7 is our own evidence.

**Architecture (paper 3.1 to 3.4)**
- **Encoder-only transformer** that follows the T5 encoder (3.2), 120M parameters fosr the base model (5.1). It forecasts directly for many future steps at once, not one step at a time.
- **Input:** each series is standardised with its own mean and standard deviation and passed through an inverse hyperbolic sine (3.1), which damps extreme values. The series is cut into non-overlapping patches, and each patch is embedded together with a time index and a mask that marks missing values and known-future covariates (3.1). A special REG token separates the context from the future part.
- **Two kinds of attention (3.2).** *Time attention* attends along the time axis of one series (with rotary position embeddings). *Group attention* attends across the series that belong to the same group at the same patch position. A group can be one series, the variates of a multivariate series, or a target together with its covariates. This is how the model reads covariates **in context**, with no fine-tuning: our target (ln sigma) and covariates (S, ln(1+N), SPY sigma) form one group.
- **Covariates (3.1):** numeric and categorical covariates are supported. Past-only covariates are known only up to the end of the context; known-future covariates carry values into the forecast window. We use past-only covariates (S and N are shifted so that the last row holds everything known at 09:00).
- **Output (3.2, 3.3):** 21 quantiles {0.01, 0.05, 0.1, ..., 0.9, 0.95, 0.99}, trained with the quantile (pinball) loss. We request q10, q50 and q90.
- **Context:** pretrained with 2,048 steps, then extended to 8,192 (3.3). We use 512 (and 256 or 128 in the variants), well inside that range.

**Pretraining (paper 4, 3.3)**
- Objective: quantile loss only, computed on target series.
- Data: real **univariate** series (Chronos and GIFT-Eval pretraining sets) plus **synthetic** data. Synthetic univariate series come from AR, ETS, TSI (trend-seasonality-irregularity) and KernelSynth-style generators and a temporal causal model; synthetic **multivariate** series are built by "multivariatizers" that add instantaneous correlations or lead-lag and cointegration structure to those univariate series (4.1, 4.2). The covariate ability therefore comes mostly from synthetic data, not from real market data.
- Training runs in two stages (context 2,048, then 8,192). Number of steps, hardware and optimiser are not stated in the parts of the paper we read.

**What the authors say about limits (paper 5.2, 5.4, 6)**
- In-context covariates give "the largest gains" on the covariate subset of fev-bench, but gains from modelling a multivariate series jointly are "modest".
- Only numeric and categorical covariates are supported; text (for example headlines) must be turned into numbers first. That is exactly why we feed S and N from a separate sentiment model.
- Longer context helps on some benchmarks (GIFT-Eval), so the shorter-context gain we saw (9.5) is a finding about our data, not a general rule.
- Headline benchmark numbers (paper Tables 3 to 5): fev-bench SQL skill score 47.3% against 42.6% for the runner-up (TiRex); GIFT-Eval WQL 51.4% against 51.0% (TimesFM-2.5).

**Why this matters for our task**
- The model is general, not trained for volatility. It follows the level of the ln sigma series (log correlation 0.66 at h = 1 on test in `chronos_pred_vs_actual.png`), but its median is biased low for QLIKE (9.3), which is why the scale factor kappa (k in this report) is needed.
- Headlines are not seen by Chronos-2 at all. They enter only as the two numbers S and ln(1+N) per stock and day, produced by our own sentiment model, so any weakness of the sentiment score or of the 7-month news history limits what the covariates can add. We did not test why the covariate effect is weak.

**Computational cost (measured here)**
- Model: 120M parameters, loaded once in about 90 s (first download; later runs read the local cache).
- Inference: one call for 50 stocks x 512 context x 21 horizons takes about 0.2 to 0.9 s on the GPU in this environment (about 0.3 s per configuration on average). The full walk-forward (153 days x 3 configurations, 482k forecast rows) took 90 s. A daily app job for 50 stocks needs about one second plus the cost of fetching prices.
- No training, so no training time or checkpoint to store; the only artefact is the pretrained weights.

### 9.10 MSE on ln sigma, HAR and Price-Range Coverage (PLAN Section 8)

These complete the evaluation required by PLAN section 8. They are computed in the last cells of `chronos.ipynb` (HAR is now in the notebook too; `chronos_scripts/` keeps the variant experiments).

**MSE on ln sigma and QLIKE, all horizons (h = 1..21).** `_k` = multiplied by the factor fitted on tuning; k is for QLIKE only, so MSE on the log scale is read on the raw median.

| Model | QLIKE tuning | QLIKE test | MSE ln sigma tuning | MSE ln sigma test |
|---|---|---|---|---|
| naive | 0.776 | 1.139 | 0.274 | 0.318 |
| EWMA | 0.403 | 0.561 | 0.205 | 0.204 |
| HAR (raw / `_k`) | 0.513 / 0.396 | 0.864 / 0.554 | 0.160 / 0.198 | 0.203 / 0.200 |
| chronos2 (raw / `_k`) | 0.466 / 0.381 | 0.781 / 0.528 | **0.154** / 0.189 | **0.193** / 0.187 |
| chronos2+s (raw / `_k`) | 0.478 / 0.385 | 0.764 / 0.514 | 0.156 / 0.191 | 0.191 / 0.189 |
| chronos2+s+n (raw / `_k`) | 0.476 / 0.386 | 0.752 / 0.510 | 0.156 / 0.194 | 0.189 / 0.189 |

- On the log scale, raw Chronos-2 is the best model in both splits (MSE 0.154 and 0.189 to 0.193, against EWMA 0.205 and 0.204, HAR 0.160 and 0.203). `chronos2+s+n` is significantly better than EWMA (-0.049 tuning, -0.020 test) and HAR (-0.003 and -0.014). Multiplying by k makes the log-scale error worse (for example 0.154 to 0.189 on tuning) because k moves the forecast away from the log median; that is expected, since k is chosen for QLIKE.
- **Covariates, again mixed:** `chronos2+s+n` vs `chronos2` on MSE is -0.0039 on test (better, CI -0.0055 to -0.0024) and +0.0027 on tuning (worse, CI +0.0013 to +0.0041). Same pattern as QLIKE (9.3): the effect of S and N changes sign between periods.
- QLIKE app model (`chronos2+s+n_k`) vs EWMA: -0.0450 on test (CI -0.0594 to -0.0312) and -0.0176 on tuning; vs HAR_k: -0.0434 and -0.0097. All excluding 0.

**Price-range coverage (PLAN 6.8).** Range for horizon H: `P0 * exp(+/- z * sigma_H)`, `sigma_H = sqrt(sum_{h<=H} sigma_hat(h)^2)`, P0 = close of the previous trading day, z = 1.2816 (80%) and 1.96 (95%). Actual = `ln(C[d+H-1] / C[d-1])`. Share of cases inside the range, over all 50 stocks and all forecast days with an observed outcome:

| Model | split | cov80 H=1 | H=5 | H=10 | H=21 | cov95 H=1 | H=5 | H=10 | H=21 |
|---|---|---|---|---|---|---|---|---|---|
| EWMA | test | 0.828 | 0.808 | 0.781 | 0.704 | 0.946 | 0.937 | 0.927 | 0.879 |
| chronos2+s+n raw (k = 1) | test | 0.754 | 0.729 | 0.704 | 0.633 | 0.907 | 0.897 | 0.884 | 0.823 |
| **chronos2+s+n x 1.22 (app)** | test | **0.834** | **0.819** | **0.792** | **0.721** | **0.947** | **0.943** | **0.940** | **0.894** |
| EWMA | tuning | 0.838 | 0.827 | 0.852 | 0.857 | 0.946 | 0.953 | 0.961 | 0.969 |
| chronos2+s+n raw (k = 1) | tuning | 0.758 | 0.753 | 0.776 | 0.764 | 0.912 | 0.909 | 0.923 | 0.937 |
| **chronos2+s+n x 1.22 (app)** | tuning | **0.838** | **0.830** | **0.857** | **0.858** | **0.948** | **0.952** | **0.967** | **0.972** |

- The correction is needed for the ranges too: without k the 80% range covers only 73% to 76% at 1 to 5 days.
- With k = 1.22 the 80% and 95% ranges are well calibrated at 1 day and 1 week on test (0.83 and 0.82 for 80%; 0.95 and 0.94 for 95%) and slightly too wide on tuning at longer horizons.
- **At 1 month (H = 21) the test coverage is too low** (0.721 for the 80% range, 0.894 for 95%), while on tuning it is too high (0.858 and 0.972). The ranges are therefore too narrow in the test period (September to December 2026, which includes the October volatility episode and the November NVDA gap) and too wide in the calm tuning period. Coverage at long horizons depends on the period.
- The Chronos-2 ranges are about as well calibrated as the EWMA ranges, not better. The extra value of Chronos-2 is the lower QLIKE and MSE, not coverage.
- The 3-month range (PLAN 6.8, where sigma_hat reverts to the one-year mean for h > 21) was not evaluated.

**Does sentiment help a linear model too? (HAR + S, HAR + S + N).** Quick cross-check with `chronos_scripts/har_sentiment.py`. The pre-`BIRTH` HAR above cannot learn a sentiment coefficient (S = N = 0 before 29 Apr 2026), so here HAR is refitted on the tuning period only (29 Apr to 31 Aug 2026, targets also inside that period) with and without S and ln(1+N) of the last known row, and scored on test (1 Sep to 4 Dec 2026), all horizons, k fitted on tuning.

| Model | QLIKE (with k) | MSE ln sigma |
|---|---|---|
| HAR (tuning-only fit) | 0.5396 | 0.1955 |
| HAR + S | 0.5397 | 0.1955 |
| HAR + S + N | 0.5395 | 0.1954 |

Adding sentiment changes HAR by nothing measurable on test (S: QLIKE +0.0002, CI -0.0009 to +0.0014; S+N: -0.0003, CI -0.0015 to +0.0011; MSE differences below 0.0001, all CIs include 0). The model is fitted on only about 4 months of data. A linear model finds no use for S and N here, which agrees with the mixed Chronos-2 result (9.3).

### 9.11 Experiment 1: Longer History With FNSPID (2018 to June 2020)

Script: `chronos_scripts/exp_fnspid.py` (data: `fnspid_filter.py`; crash-month check: `exp_fnspid_ex_covid.py`). Same pipeline as 9.1 (S and N from the headline-trained DeBERTa, 09:00 New York window, zero-shot Chronos-2 with context 512, h = 1..21), different news source and period.

**Data and what it really is.** The FNSPID file `All_external.csv` (Hugging Face `Zihan1004/FNSPID`) holds 82,820 rows for our tickers, but only for **2009-06-22 to 2020-06-11**, not up to 2023, and for **41 of the 50 tickers** (MSFT, META, GS, CVX, COST, NKE, NUE, PLD, PYPL are missing). **99.5% of the rows carry only a date, not a time.** A date-only article dated D is placed at 12:00 New York on D, so it may be counted up to one day late but never early (no look-ahead). Only 44.7% of the headlines mention their own company or ticker; the rest are list and market-wide articles ("Stocks That Hit 52-Week Highs", "71 Biggest Movers") and are dropped. After de-duplication 36,812 rows remain (35,396 unique headlines scored). Evaluation set: 41 tickers x 614 trading days (2018-01-02 to 2020-06-10), 25,174 rows; 30.9% of ticker-days have news, mean N on those days 2.19, S mean 0.265 and std 0.543. FNSPID articles come from Benzinga; the larger FNSPID file `nasdaq_exteral_data.csv` (about 23 GB, to 2023) was not used.

**Split:** tuning 2018-01-02 to 2019-06-28 (k fitted here), test 2019-07-01 to 2020-06-10. HAR is fitted before 2018. Because the test contains the COVID crash, results are shown with and without February to March 2020.

| QLIKE (k from tuning) | tuning | test | test without Feb-Mar 2020 |
|---|---|---|---|
| naive | 1.072 | 2.663 | - |
| EWMA | 0.592 | 1.883 | 0.568 |
| HAR (`_k`) | 0.533 | 1.472 | - |
| chronos2_k (k = 1.41) | 0.538 | 1.392 | 0.490 |
| chronos2+s_k (k = 1.39) | 0.537 | 1.349 | **0.479** |
| chronos2+s+n_k (k = 1.39) | 0.536 | 1.367 | 0.482 |

- `chronos2_k` beats EWMA: -0.054 on tuning and -0.474 on test (CI -0.666 to -0.303), -0.079 on test without the crash (CI -0.105 to -0.054). Against HAR it is equal on tuning (+0.0045, CI includes 0) and better on test (-0.077, CI -0.117 to -0.036).
- **Sentiment S:** `chronos2+s_k - chronos2_k` is -0.0012 on tuning (CI -0.0055 to +0.0026, not significant), -0.0418 on test (CI -0.0787 to -0.0093), and **-0.0111 on test without the crash (CI -0.0142 to -0.0079)**, about 2% of QLIKE. Inside the crash months it is -0.190 (CI -0.382 to +0.011, not significant).
- **S + N:** -0.0024 on tuning (not significant), -0.0235 on test (CI -0.0471 to -0.0014), -0.0080 without the crash (CI -0.0113 to -0.0043). S+N is worse than S alone in this experiment (test 1.367 against 1.349, without the crash 0.482 against 0.479).
- MSE on ln sigma (raw median): Chronos-2 is better than EWMA (-0.043 tuning, -0.087 test); S and S+N move it by less than 0.004, not significant.
- Test is dominated by February to March 2020: QLIKE in 2020-02 is 13.7 for EWMA and 9.3 for `chronos2_k`, so the mean over the whole test mostly reflects that month.

### 9.12 Experiment 2: Application Conditions (Finnhub + Alpaca, December 2025 to December 2026)

Script: `chronos_scripts/exp_app.py` (data: `finnhub_fetch.py`). 50 tickers, context 512, same evaluation as 9.11.

**Data.** Finnhub's free tier returns history only from about **2025-12-10** and at most about 250 articles per call (3 single days for NVDA were truncated: 2026-02-26, 03-17, 03-18). The script splits date windows until a call returns fewer than 240 articles. Finnhub total volume is dominated by Yahoo (about 12.7 relevant headlines per stock and day, against 2.1 for Alpaca), which would make N jump about six times at the change of source on 2026-04-29. The experiment therefore uses **Finnhub's Benzinga articles only** (about 1.7 per stock and day, comparable to Alpaca). After de-duplication: 25,575 articles (10,435 Finnhub/Benzinga, 15,140 Alpaca), 24,544 (ticker, headline) rows after the alias filter, 21,964 unique headlines scored. Evaluation set: 50 tickers x 233 trading days (2026-01-02 to 2026-12-04), 11,650 rows, 69.7% of ticker-days with news, mean N 2.94, S mean 0.400 and std 0.476. Context rows before 2025-12-10 have S = N = 0.

**Split:** tuning 2026-01-02 to 2026-06-30 (k fitted here, k = 1.37 for every model), test 2026-07-01 to 2026-12-04.

| | QLIKE tuning | QLIKE test | MSE ln sigma tuning | MSE ln sigma test |
|---|---|---|---|---|
| naive | 0.985 | 1.017 | 0.286 | 0.311 |
| EWMA | 0.474 | 0.523 | 0.187 | 0.224 |
| HAR (QLIKE with `_k`; MSE on the raw HAR) | 0.449 | 0.501 | 0.172 | 0.190 |
| chronos2 (raw / `_k`) | 0.674 / 0.430 | 0.664 / 0.483 | 0.168 | 0.184 |
| chronos2+s (raw / `_k`) | - / 0.427 | - / 0.480 | 0.169 | 0.182 |
| chronos2+s+n (raw / `_k`) | - / 0.434 | - / 0.482 | 0.169 | 0.182 |

- `chronos2_k` beats EWMA (-0.044 tuning, -0.034 test) and HAR_k (-0.019 on both), all with CIs that exclude 0.
- **Sentiment S:** `chronos2+s_k - chronos2_k` is **-0.0038 on tuning (CI -0.0065 to -0.0012) and -0.0035 on test (CI -0.0061 to -0.0009)**, about 1% of QLIKE, with the same sign in both periods. `+s+n_k`: +0.0036 on tuning (CI +0.0007 to +0.0072, worse) and -0.0019 on test (CI -0.0046 to +0.0007, not significant).
- On MSE of ln sigma the picture is mixed: S and S+N are slightly **worse** on tuning (+0.0012 and +0.0016, significant) and slightly better on test (-0.0021 and -0.0026, significant).
- The 80% price-range coverage was not repeated for this experiment.

### 9.13 What the Three Evaluations Say About Sentiment

Effect on QLIKE against plain `chronos2_k` (negative = sentiment helps; "sig" = 95% bootstrap CI excludes 0):

| Evaluation | S: tuning | S: test | S + N: tuning | S + N: test |
|---|---|---|---|---|
| Alpaca only, 2026-04 to 2026-12 (9.3) | +0.0041 sig (worse) | **-0.0109 sig** | +0.0053 sig (worse) | **-0.0154 sig** |
| FNSPID, 2018 to 2020-06 (9.11) | -0.0012 | **-0.0418 sig** (ex-crash -0.0111 sig) | -0.0024 | **-0.0235 sig** (ex-crash -0.0080 sig) |
| Finnhub + Alpaca, 2025-12 to 2026-12 (9.12) | **-0.0038 sig** | **-0.0035 sig** | +0.0036 sig (worse) | -0.0019 |

- **S alone lowers QLIKE in five of six splits and significantly in four,** across two news sources and three periods. The one split where it is worse (Alpaca only, tuning) is significantly worse. The size is small, about 1 to 2% of QLIKE. This is a more consistent picture than the 7-month Alpaca result alone suggests (9.3), but it is not unanimous.
- **Adding N (headline count) on top of S does not help consistently:** `+s+n` is worse than `+s` in four of six splits (Alpaca tuning, FNSPID test, Finnhub tuning and test) and better in two (Alpaca test, FNSPID tuning), and the differences are small. The evidence points to **S alone** as the more useful covariate, and N is still useful for display (badges, "most covered").
- The gain is small and not uniform: on MSE of ln sigma (9.10 and 9.12) it is mixed, and it depends on the period. The claim to make is that S gives a **small, fairly consistent QLIKE improvement**, not a large one.
- **Calibration factor k is not constant:** 1.21 (Alpaca only, tuning Apr to Aug 2026), 1.37 (Dec 2025 to Jun 2026), 1.39 to 1.41 (2018 to 2019). It must be re-fitted from recent forecasts and outcomes rather than fixed.
- **Not tested:** any other form of sentiment feature (for example absolute sentiment or abnormal news count), the full FNSPID file for 2020 to 2023, and price-range coverage for Experiments 1 and 2.

### 9.14 How Much Information Do S and N Carry? (Why the Sentiment Effect Is Small)

Script: `chronos_scripts/sentiment_signal.py`. Independent of Chronos-2: pooled Spearman correlation between each feature (last known row, news up to 09:00 of day d) and the volatility surprise of day d, `ln sigma(d) - ln EWMA(d)`.

| Feature | Finnhub + Alpaca 2026 | FNSPID 2018 to 2020-06 |
|---|---|---|
| S (signed) | +0.013 | +0.014 |
| \|S\| (strength, no direction) | +0.013 | +0.017 |
| N (headline count) | +0.050 | +0.026 |
| N relative to the stock's own 60-day mean | **+0.078** | **+0.041** |

- Neither the direction of sentiment (S) nor its strength (\|S\|) carries much information about the next day's volatility surprise (0.013 to 0.017). The strongest feature is a **spike in headline count relative to the stock's usual level** (0.078 and 0.041), about three to five times more. Every correlation is below 0.08 (under 1% of the variance), so the achievable gain from news features is small whatever the feature.
- N relative to the stock's own mean and \|S\| were **not** fed to Chronos-2; the covariates used in 9.3 to 9.13 are S and ln(1+N). Whether the relative count would raise the QLIKE gain beyond the 1 to 2% of S is untested.
- N does not pass through the sentiment model, and it is the strongest feature. The headline-trained model replaced the scenario E model in this run (see 9.15); the S correlation with volatility is as small as before, so the sentiment score itself is not what limits the gain. Comparing with another scorer (for example FinBERT-tone) was not done.

### 9.15 Re-run With the Headline-Trained Sentiment Model (2026-12-19)

S was first computed with the scenario E model (`deberta-v3-base_E_combined_seed45_cw_ls0.1`) and then re-computed with the app model from Stage 11 (`deberta-v3-base_headlines_seed45_cw_ls0.1`, Section 12). Everything else is unchanged: same prices (capped at 2026-12-04), same news files, same splits, same Chronos-2 settings. Only the S and N columns of `dataset.parquet`, `dataset_fnspid.parquet` and `dataset_app.parquet` were rebuilt, and all forecasts and tables above were re-run. The target-only results (`chronos2`, EWMA, HAR, and the variants without S) are identical to the earlier run, which is a check that nothing else changed.

Effect of S on QLIKE against `chronos2_k` (negative = S helps), old scorer to new scorer:

| Evaluation | S tuning | S test | S+N tuning | S+N test |
|---|---|---|---|---|
| Alpaca only | +0.0005 to +0.0041 | -0.0099 to -0.0109 | +0.0033 to +0.0053 | -0.0056 to -0.0154 |
| FNSPID | -0.0015 to -0.0012 | -0.0373 to -0.0418 | -0.0024 to -0.0024 | -0.0175 to -0.0235 |
| Finnhub + Alpaca | -0.0055 to -0.0038 | -0.0039 to -0.0035 | +0.0035 to +0.0036 | -0.0008 to -0.0019 |

- **The new scorer is not clearly better.** Of the 12 comparisons, 10 change by less than 0.005. The two larger changes are both gains on test for S+N (Alpaca -0.0056 to -0.0154, FNSPID -0.0175 to -0.0235). The largest loss is Alpaca tuning (S: +0.0005 to +0.0041). The overall verdict on sentiment (9.13) does not change: a small gain in most splits, a small loss in the Alpaca tuning split.
- The new model scores more positive on average (S mean 0.400 against 0.03 on Finnhub + Alpaca; 0.265 against 0.10 on FNSPID), and S on its own carries about the same weak signal for volatility (9.14).
- **Caution on the data window.** A first re-run let the yfinance download run to 2026-12-18 while the news file stops at 2026-12-06. That inflated the apparent gain of the new scorer over the old one, because the baselines' test windows differed. The notebook now caps the download at 2026-12-04, and only that capped run is reported here.

---

## 10. Future Experiments: Sentiment Model (Proposed, Not Run)

Nothing in this section has been run. External figures come from model pages and preprints and were not verified by us.

### 10.1 Laya (Decision Model)

Laya (`convaiinnovations/laya`, https://huggingface.co/convaiinnovations/laya) takes a text, a question and a list of options and returns a probability per option, which maps directly to our score `s = p_pos - p_neg`. It uses a ModernBERT-large backbone with a small decision head, about 421M parameters in total. It is still a transformer encoder. Its reported accuracy without fine-tuning is low (0.362 on a typed-decisions benchmark, against 0.766 for the fine-tuned variant, not financial data), so it is a base to fine-tune rather than a zero-shot model. We found no results on Financial PhraseBank, FiQA or financial tweets.

| Run | Setup | Question it answers |
|---|---|---|
| L0 | Laya zero-shot, options positive / negative / neutral | Is a decision model usable without training? |
| L1 | Laya fine-tuned on the scenario E data | Does it beat E-DeBERTa? |
| L2 | ModernBERT-large with a plain classification head, same recipe | Does any gain come from the decision head, or only from the larger backbone? |

**Fair comparison:** the same scenario E splits (no re-splitting); PB test, TW test and FiQA; `avg3` against E-DeBERTa (0.770, seed 45); seeds 42, 43 and 45 for both the new models and the DeBERTa baseline; training time, inference time per headline and memory.

**To check first:** the licence on the official model page (Apache 2.0 was seen only on mirror and third-party listings), whether the `laya` package supports fine-tuning, and whether the GPU can hold it.

**Parameter counts** (our models counted from the saved scenario E files, all weights including embeddings; Laya from its model page):

| Model | Parameters | Laya is |
|---|---|---|
| bert-base-uncased | 109.5M | 3.8x larger |
| finbert-pretrain | 109.8M | 3.8x |
| finbert-tone | 109.8M | 3.8x |
| roberta-base | 124.6M | 3.4x |
| deberta-v3-base (current model) | 184.4M | 2.3x |
| Laya | about 421M | - |

### 10.2 Other Candidates

| Candidate | Why try it | Note |
|---|---|---|
| TF-IDF + logistic regression or linear SVM | Non-deep-learning floor | Cheap, CPU only |
| TextCNN or BiLSTM with GloVe / fastText | Classic non-transformer deep learning | Cheap |
| Mamba (pretrained, then fine-tuned) | The main modern non-transformer (state space model) | Setup on Windows may be difficult |
| Small LLM (about 1 to 4B), zero-shot then LoRA | May transfer better to FiQA, our weakest set | Transformer; much larger and slower; may have seen the public datasets in pretraining |
| Kev (open-weight decision model on Qwen3.5) | Open decision model, zero-shot comparator | Sources disagree on its sizes; download page and licence not confirmed |

Not planned: **Jev** (closed, paid API, headlines would leave the machine) and **Next-Concept Modeling** (arXiv:2610.14162, a text generation framework with a transformer generator; no classification experiment found in the parts read), which can be cited as related work only.

**Expectation to state honestly:** with the small training set, no non-transformer is expected to beat E-DeBERTa; their value is to justify the choice. A better sentiment classifier also does not imply a better volatility forecast (9.14).

## 11. Stage 10: LLM Labelers for Alpaca Headlines

**Source:** `llm_eval.ipynb`, run on 2026-12-14. Labels are in `app_labels/llm_validation.csv` and `app_labels/alpaca_llm_labels.csv`.

**Question:** the 15,142 Alpaca headlines have no human labels. Can LLMs label them well enough to be used as training or evaluation data?

**Short answer:** not for this project. Against human labels, the majority vote of three LLMs reaches macro-F1 0.878 on news headlines (SEntFiN) and 0.874 on PhraseBank. On 150 Alpaca headlines it scores 0.857 against the author's labels, which were made with AI assistance (Section 12.8). The target is about 0.90, so LLM labels are not used.

### 11.1 Method

The procedure follows the workflow of Pangakis and Wolken (2025): write the label rules, compare the LLM with human labels on a trial set, improve the rules, then test on unseen human-labelled texts. The choice of metrics and the rule that test data must not be used to improve the prompt follow Törnberg (2024).

| Step | What was done |
|---|---|
| Labelers | Sonnet 5.5, Haiku 5.5 (both as Claude Code subagents) and Gemini ("4 Hydrogen" in the Gemini web app, temporary chats). Combined label = majority vote |
| Human labels | SEntFiN: news headlines, 3 annotators (Sinha et al., 2022). PhraseBank `Sentences_50Agree`: 16 annotators with finance backgrounds (Section 4.2) |
| Trial set | 100 random SEntFiN headlines, one round of rule changes |
| Test set | 300 other SEntFiN headlines and 300 PhraseBank sentences, with the rules frozen |
| Alpaca sample | 150 random headlines, labelled by the author with AI assistance (not checked by a human) |

All samples are random with seed 45. All three models got the same rules. No model saw the human labels or another model's answers.

**Two differences from the paper:** the human labels come from existing datasets instead of new annotation, because this is a one-person project. The samples are also smaller (100 and 600 texts, against 250 and 1,000 per task in the paper).

### 11.2 Pilot: Haiku Against Opus

Haiku 5.5 and Opus 5.5 first labelled the first 300 Alpaca headlines with an earlier version of the rules. They agreed on 94.3% (macro-F1 0.905, kappa 0.856). This only shows that two models from the same company agree with each other, not that either is correct. The main test therefore uses human labels, and Opus is no longer used as the reference.

### 11.3 Trial Set: Improving the Rules

| Labeler | Macro-F1, first rules | Macro-F1, final rules |
|---|---|---|
| Sonnet 5.5 | 0.898 | 0.920 |
| Haiku 5.5 | 0.860 | 0.917 |
| Gemini | 0.823 | 0.875 |
| Majority vote | 0.877 | 0.909 |

The change added rules for analyst opinions, executives leaving, bonus shares and pledged shares. These scores are optimistic, because the rules were tuned on the same 100 headlines. Only the test set below counts as the result.

### 11.4 Test Set Results

Macro-F1 with 95% bootstrap intervals:

| Labeler | SEntFiN (n = 300) | PhraseBank (n = 300) | Both (n = 600) | Kappa, both |
|---|---|---|---|---|
| Sonnet 5.5 | 0.868 [0.829, 0.906] | 0.866 [0.823, 0.905] | 0.867 [0.841, 0.894] | 0.782 |
| Haiku 5.5 | 0.874 [0.834, 0.911] | 0.852 [0.804, 0.894] | 0.867 [0.840, 0.895] | 0.785 |
| Gemini | 0.881 [0.840, 0.917] | 0.880 [0.833, 0.919] | 0.884 [0.857, 0.910] | 0.812 |
| **Majority vote** | **0.878** [0.837, 0.914] | **0.874** [0.830, 0.911] | **0.877** [0.850, 0.904] | **0.801** |

F1 per class for the majority vote:

| Class | SEntFiN | PhraseBank |
|---|---|---|
| Negative | 0.894 (84 texts) | 0.903 (29 texts) |
| Neutral | 0.850 (114 texts) | 0.893 (173 texts) |
| Positive | 0.889 (102 texts) | 0.824 (98 texts) |

### 11.5 Findings

1. **The three models perform about the same.** Gemini has the highest score, but the intervals overlap widely.
2. **The majority vote is not shown to be better than a single model.** The difference in macro-F1 is +0.010 [−0.003, 0.024] against Sonnet, +0.010 [−0.001, 0.022] against Haiku and −0.007 [−0.022, 0.007] against Gemini. All three intervals contain 0.
3. **Disagreement between the models is a useful warning.** All three agreed on 544 of 600 test texts, where the vote was right 90.6% of the time. On the other 56 texts it was right only 57.1% of the time. This is the main benefit of using three models.
4. **Most errors involve neutral.** The vote confused positive with negative in only 5 of 600 texts. On PhraseBank, it called 23 of 98 positive sentences neutral.
5. **Ambiguous human labels explain part of the gap.** On the 136 PhraseBank sentences where every annotator agreed, the vote reaches 0.949. This matches Section 4.2. Some human labels also look questionable, for example "IOC reports Rs 961-crore net loss in December quarter", labelled neutral in SEntFiN.

### 11.6 Opus 5.5 as a Comparison

Opus 5.5 labelled the same texts with the same frozen rules. This was done after the results above were known, to see whether a larger model does better. It is not part of the majority vote.

| Test set | Opus 5.5 macro-F1 | Majority vote | Gemini |
|---|---|---|---|
| SEntFiN (n = 300) | 0.878 [0.838, 0.914] | 0.878 | 0.881 |
| PhraseBank (n = 300) | 0.877 [0.834, 0.914] | 0.874 | 0.880 |
| Both (n = 600) | 0.879 [0.853, 0.906] | 0.877 | 0.884 |
| PhraseBank, all annotators agree (n = 136) | 0.968 [0.930, 0.994] | 0.949 | 0.968 |

Opus 5.5 on both test sets (accuracy 0.877, kappa 0.803):

| Class | Precision | Recall | F1 | Texts |
|---|---|---|---|---|
| Negative | 0.857 | 0.956 | 0.904 | 113 |
| Neutral | 0.868 | 0.895 | 0.882 | 287 |
| Positive | 0.904 | 0.805 | 0.852 | 200 |

1. **Opus is not shown to be better than the other labelers.** The difference in macro-F1 is +0.012 [−0.007, 0.031] against Sonnet, +0.012 [−0.003, 0.028] against Haiku, −0.005 [−0.021, 0.012] against Gemini and +0.002 [−0.013, 0.017] against the vote. All four intervals contain 0.
2. **The models mostly make the same errors.** Opus differs from the human label on 74 of 600 texts. On 49 of them, all four models give the same answer. The largest group is 17 PhraseBank sentences that people labelled positive and all four models labelled neutral.
3. **What this suggests:** a stronger model alone is unlikely to raise the score much. Possible reasons are ambiguous human labels, different label rules, or a bias that all four models share. The 49 texts are listed in `llm_eval.ipynb` and still need to be read by hand to tell these apart.

Opus was therefore not added to the majority vote. Choosing a model because of its score on this test set would also make the result too optimistic.

### 11.7 Alpaca Sample

| Label | Sonnet 5.5 | Haiku 5.5 | Gemini | Majority vote |
|---|---|---|---|---|
| Negative | 22 | 24 | 24 | 24 |
| Neutral | 110 | 100 | 97 | 101 |
| Positive | 18 | 26 | 29 | 25 |

All three models agree on 90.7% of the 150 headlines, and there was no three-way tie.

The author then labelled the same 150 headlines with AI assistance: 28 negative, 93 neutral and 29 positive. These labels have not been checked by a human, so the scores below measure agreement between AI labelers, not accuracy. Section 12.8 adds a second label version. Scores against those labels:

| Labeler | Accuracy | Macro-F1 | Kappa | F1 negative | F1 neutral | F1 positive |
|---|---|---|---|---|---|---|
| Sonnet 5.5 | 0.860 | 0.819 | 0.717 | 0.880 | 0.897 | 0.681 |
| Haiku 5.5 | 0.873 | 0.850 | 0.758 | 0.885 | 0.902 | 0.764 |
| Gemini | 0.853 | 0.831 | 0.724 | 0.885 | 0.884 | 0.724 |
| **Majority vote** | **0.880** | **0.857** [0.790, 0.915] | **0.769** | 0.885 | 0.907 | 0.778 |
| Opus 5.5 (comparison) | 0.887 | 0.861 | 0.779 | 0.885 | 0.914 | 0.784 |

The vote and the author's labels differ on 18 headlines, and neutral is involved in all of them. In 13 of the 18, the vote chose neutral where the author's label is positive or negative. Some of these headlines do not state a direction, such as "Citigroup Adjusts Nike Price Target to $39", so the author's label can be doubtful too.

### 11.8 Limitations

- **Small Alpaca check.** The 150 headlines contain only 28 negative and 29 positive ones, so the interval is wide and includes 0.90.
- **Possible data contamination.** SEntFiN and PhraseBank are public, so the models may have seen them in training. Törnberg (2024) warns about this. The scores may be too high.
- **Gemini is hard to reproduce.** The web app does not give an exact model version or settings, and Google can change them.
- **One run per text.** Whether a model gives the same label twice was not tested.
- **Batch labelling.** Each model labelled 75 to 100 texts per file, so one text may have influenced the label of another.
- **Different label rules.** The annotators of SEntFiN and PhraseBank used their own instructions, not the rules in this project.
- **Alpaca labels are AI-assisted.** The author, a student who is not a finance expert, labelled the sample with AI assistance and the help of translations. No human has checked the labels, so the Alpaca comparison is between AI labelers. Consistency over time has not been measured.

### 11.9 Decision and Next Steps

**LLM labels are not used.** The target is a macro-F1 of about 0.90, and the majority vote scores below it on SEntFiN (0.878), PhraseBank (0.874) and Alpaca (0.857). The full Alpaca set is not labelled with LLMs. This section stays in the report as a tested option that was not adopted.

1. Train on existing labelled headline datasets instead, after checking how each one was labelled.
2. Keep the 150 labelled Alpaca headlines as a test set only, never for training.
3. Score DeBERTa-v3 on those 150 headlines and compare it with the majority vote (0.857). Done in Section 12.8.

### 11.10 References

- Pangakis, N., & Wolken, S. (2025). Keeping humans in the loop: Human-centered automated annotation with generative AI. *Proceedings of the International AAAI Conference on Web and Social Media, 19*(1), 1471–1492. https://doi.org/10.1609/icwsm.v19i1.35883
- Sinha, A., Kedas, S., Kumar, R., & Malo, P. (2022). SEntFiN 1.0: Entity-aware sentiment analysis for financial news. *Journal of the Association for Information Science and Technology, 73*(9), 1314–1335. https://doi.org/10.1002/asi.24634
- Törnberg, P. (2024). Best practices for text annotation with large language models. *Sociologica, 18*(2), 67–85. https://doi.org/10.6092/issn.1971-8853/19461

# Most recent experiment : 14/12/2026 : changing into specialized headline dataset

## 12. Stage 11: Training on Headline Datasets Only

**Source:** `main_colab.ipynb`, run on Google Colab on 2026-12-14. The saved models are on Google Drive (`volty_models/*_headlines_seed45_cw_ls0.1`).

**Why:** the app scores news headlines (Finnhub, Alpaca). PhraseBank (full sentences) and Twitter (tweets) do not look like headlines, and Section 11 showed LLM labels are not good enough to label Alpaca. So this stage trains on existing human-labelled headline datasets instead (step 1 of Section 11.9).

### 12.1 Setup

| Source | Content | Notes |
|---|---|---|
| Mendeley | Indian market headlines | First 10,957 rows only. The rest are generated paraphrases with unreliable labels |
| SEntFiN | Indian news headlines, 3 annotators | Same dataset as the Section 11 test set |
| Investing.com | Global market headlines | Hugging Face `MASHXD/investing_financial_news_headlines` |
| Canadian | Press-release titles | Hugging Face `Jean-Baptiste/financial_news_sentiment`, title column only |

- **Cleaning:** HTML unescape, URLs removed, mentions and cashtags normalised, emoji to text, whitespace fixed. Empty texts removed.
- **Conflicts and duplicates:** headlines that appear with different labels (case-insensitive) are dropped completely, then remaining duplicates are dropped.
- **Split:** 70 / 15 / 15, stratified by label, split seed 42. The test set has 4,967 headlines (1,230 negative, 1,760 positive, 1,977 neutral).
- **Recipe:** the same as scenario E (Section 6): class-weighted CE (weights negative 1.346, positive 0.941, neutral 0.837), LS 0.1, LR 2e-5, batch 32, 5 epochs, 10% warmup + linear decay, max length 64, seed 45, best epoch by val macro-F1.

### 12.2 Results (Seed 45)

| Model | Best epoch | Train F1 | Val F1 | Gap | Test macro-F1 | Test weighted F1 | Test accuracy |
|---|---|---|---|---|---|---|---|
| BERT-base | 2 | 0.924 | 0.839 | 0.085 | 0.839 | 0.837 | 0.838 |
| FinBERT-pretrain | 5 | 0.982 | 0.837 | 0.146 | 0.842 | 0.839 | 0.839 |
| FinBERT-tone | 5 | 0.987 | 0.839 | 0.148 | 0.841 | 0.839 | 0.839 |
| RoBERTa-base | 5 | 0.959 | 0.850 | 0.108 | **0.853** | **0.850** | **0.851** |
| **DeBERTa-v3-base** | 3 | 0.942 | **0.851** | 0.091 | 0.850 | 0.847 | 0.848 |

Train F1 is measured on the full train split at the selected epoch. DeBERTa is selected by val macro-F1 (0.8510 vs RoBERTa 0.8505).

**Test macro-F1 per source:**

| Model | Canadian | Investing.com | Mendeley | SEntFiN |
|---|---|---|---|---|
| BERT-base | 0.587 | 0.781 | 0.856 | 0.886 |
| FinBERT-pretrain | 0.627 | 0.782 | 0.881 | 0.881 |
| FinBERT-tone | 0.661 | 0.783 | **0.882** | 0.874 |
| RoBERTa-base | **0.674** | 0.809 | 0.861 | **0.897** |
| DeBERTa-v3-base | 0.635 | **0.815** | 0.855 | 0.884 |

**F1 per class (test):** neutral is the weakest class for every model (0.809–0.818), against 0.849–0.868 for negative and 0.857–0.875 for positive. Neutral recall is the main loss (0.764–0.799): neutral headlines get called positive or negative.

### 12.3 Comparison with Stage 6 (Scenario E): Train and Val F1

Stage 6 train F1 is val F1 + gap from Section 6.3.

| Model | Train F1: E → headlines | Val F1: E → headlines | Gap: E → headlines |
|---|---|---|---|
| BERT-base | 0.975 → 0.924 (−0.051) | 0.829 → 0.839 (+0.010) | 0.146 → 0.085 (−0.061) |
| FinBERT-pretrain | 0.980 → 0.982 (+0.002) | 0.820 → 0.837 (+0.017) | 0.160 → 0.146 (−0.014) |
| FinBERT-tone | 0.926 → 0.987 (+0.061) | 0.824 → 0.839 (+0.015) | 0.102 → 0.148 (+0.046) |
| RoBERTa-base | 0.973 → 0.959 (−0.014) | 0.864 → 0.850 (−0.014) | 0.109 → 0.108 (−0.001) |
| **DeBERTa-v3-base** | 0.975 → 0.942 (−0.033) | 0.874 → 0.851 (−0.023) | 0.101 → 0.091 (−0.010) |

**Findings:**

1. **The models are much closer together on headlines.** Val F1 spans 0.837–0.851 (0.014), against 0.820–0.874 (0.054) in scenario E. The weaker models (BERT-base, both FinBERTs) gain on val, the strong ones (RoBERTa, DeBERTa) lose.
2. **DeBERTa fits the train set less and the gap shrinks (0.101 → 0.091), but val F1 falls with it (−0.023).** By the rule from Section 8.4, this is not an improvement in itself. The smaller gap mainly comes from the best epoch moving from 5 to 3.
3. **The ranking at the top holds:** DeBERTa-v3-base ≈ RoBERTa-base > the others, though by less than before.
4. **Gaps for the FinBERTs stay large (0.146–0.148):** both peak at epoch 5 with train F1 near 0.98–0.99, so they memorise the headline train set.

**Caveat: different val sets.** Scenario E's val set is PhraseBank + Twitter; this stage's val set is headlines. As in Section 6.3, val F1 and gap are only strictly comparable within one stage. A lower val F1 here can mean a harder val set, not a worse model. Sections 12.6–12.10 compare the models on the same test sets.

### 12.4 Findings

1. **DeBERTa-v3-base and RoBERTa-base tie.** DeBERTa wins val by 0.0005 and RoBERTa wins test by 0.003. Both are within single-seed noise.
2. **Canadian is the weak source (0.59–0.67).** Its titles are press-release style ("X Announces Q3 Results Conference Call"), and its label mix differs from the other sources. One combined score hides this.
3. **Domain pretraining still does not help overall.** Both FinBERTs score below RoBERTa and DeBERTa on test. They only win on Mendeley.
4. **Overfitting starts early.** Val loss is lowest at epoch 2 for all five models, then rises while val F1 stays flat.

### 12.5 Caveats

- **Single seed (45).** With about 5,000 val and test headlines, differences under about 0.005 are ties.
- **Training was split across sessions.** BERT, both FinBERTs and RoBERTa were trained in an earlier session (their curves are hardcoded in the notebook). DeBERTa was trained separately, with the same code and seed.

### 12.6 Additional Testing: PhraseBank, Twitter and FiQA

**Source:** the "Additional Testing" cells at the end of `main_colab.ipynb`, run on 2026-12-15 on a local GPU (RTX 4060).

**Test sets:** rebuilt with the stage 1–7 code: PB test 726 sentences, TW test 2,388 tweets (official `sent_valid.csv`), FiQA 1,171 texts at thresholds ±0.05, 0 and ±0.10. Sizes and label mixes match the earlier stages, and the stage 6 DeBERTa scores exactly its Section 6.3 results on them (0.871 / 0.875 / 0.563). None of these texts are in the headline train or val splits.

Macro-F1, scenario E (Section 6.3) → headline-trained model of the same architecture:

| Model | PB test | TW test | FiQA ±0.05 | avg3 |
|---|---|---|---|---|
| BERT-base | 0.829 → 0.726 (−0.103) | 0.833 → 0.704 (−0.129) | 0.523 → 0.526 (+0.003) | 0.728 → 0.652 (−0.076) |
| FinBERT-pretrain | 0.839 → 0.701 (−0.138) | 0.811 → 0.696 (−0.115) | 0.498 → 0.521 (+0.023) | 0.716 → 0.640 (−0.076) |
| FinBERT-tone | 0.841 → 0.777 (−0.064) | 0.811 → 0.697 (−0.114) | 0.493 → 0.518 (+0.025) | 0.715 → 0.664 (−0.051) |
| RoBERTa-base | 0.872 → 0.788 (−0.084) | 0.865 → 0.725 (−0.140) | 0.562 → 0.556 (−0.006) | 0.766 → 0.690 (−0.076) |
| **DeBERTa-v3-base** | 0.871 → 0.804 (−0.067) | 0.875 → 0.738 (−0.137) | 0.563 → **0.584** (+0.022) | 0.770 → 0.709 (−0.061) |

FiQA at 0 / ±0.10 for the headline models: BERT 0.481 / 0.561, FinBERT-pretrain 0.479 / 0.567, FinBERT-tone 0.475 / 0.561, RoBERTa 0.511 / 0.605, DeBERTa 0.532 / 0.633. Only the stage 6 DeBERTa was rerun here; the other E numbers are taken from Section 6.3.

**Findings:**

1. **Every headline model loses 0.06–0.14 on PB and TW.** Neither dataset is in its training data, and full sentences and tweets differ from headlines.
2. **FiQA is equal or slightly better** (−0.006 to +0.025). For DeBERTa the gain (+0.022) is above the single-seed noise of about 0.012.
3. **avg3 falls by 0.05–0.08 for every model.** avg3 is built from PB, TW and FiQA, so it favours the E models by design. It says nothing about headlines.

### 12.7 Stage 6 DeBERTa on the Headline Test Set

The reverse check: the scenario E DeBERTa scored on the 4,967-headline test set. Only 2 of these headlines are in its training data.

| DeBERTa-v3-base | All | SEntFiN | Mendeley | Investing.com | Canadian | Predicted neutral |
|---|---|---|---|---|---|---|
| **Headlines** | **0.850** | **0.884** | **0.855** | **0.815** | **0.635** | 35.0% |
| E (PB+TW) | 0.749 | 0.816 | 0.798 | 0.674 | 0.430 | 50.2% |

True neutral share: 39.8%. Paired bootstrap (1,000 resamples), headlines − E: **+0.101 [+0.089, +0.113]**.

**Findings:**

1. **Each model wins on its own kind of text.** E leads by 0.07–0.14 on sentences and tweets (Section 12.6). The headline model leads by 0.10 on headlines, and by 0.068 on SEntFiN, the headline set with documented human annotation (3 annotators).
2. **E over-predicts neutral on headlines** (50% predicted vs 40% true). The gap is largest on Canadian press-release titles and Investing.com.

### 12.8 App Labelling Convention and the Alpaca Labels

The 150 Alpaca headlines are the only test set from the app itself, so their labels decide which model fits the app. Four label versions were made, all in `app_labels/my_labels_150_v2.xlsx`. None is a human-checked gold standard, so the Alpaca scores measure agreement with a labelling convention, not accuracy.

| Version | Column | Made by | Convention | Negative / Neutral / Positive |
|---|---|---|---|---|
| v1 | `label_old` | Author, with AI assistance (Section 11.7) | Announcements mostly neutral | 28 / 93 / 29 |
| v2 | `label` | Claude (Opus 5.5), 2026-12-15 | Announcements positive "depending on context"; 12 rows flagged in `check` | 27 / 70 / 53 |
| v3 | `label_v3` | Sonnet 5.5, 2026-12-16 | Rule v3 (`app_labels/app_label_rules.md`): neutral unless the news is material | 20 / 108 / 22 |
| **v4** | `label_v4` | Sonnet 5.5, 2026-12-16 | **Rule v4 (`app_labels/app_label_rules_v4.md`), the app convention** | 23 / 22 / 105 |

#### 12.8.1 How the Training Datasets Label Headlines

Only SEntFiN documents its labelling: 3 business master's students, guideline "think like investors", consensus with the curator deciding under 2% of cases (Sinha et al., 2022). The Mendeley page names no labeller and points to a "Data Labeling Code" notebook, so its labels may be machine-made. The Investing.com card states nothing. The Canadian card says "manually validated" without details. The datasets also follow different conventions (keyword match on the cleaned data, positive / neutral / negative %):

| Headline type | SEntFiN | Mendeley | Investing.com | Canadian |
|---|---|---|---|---|
| Launch / partnership / collaboration | 6 / 90 / 4 | 11 / 86 / 2 | 73 / 17 / 10 | 45 / 55 / 0 |
| Invest / expand / acquire | 46 / 38 / 16 | 24 / 66 / 9 | 37 / 56 / 7 | 71 / 26 / 3 |
| Dividend / buyback | 32 / 53 / 15 | 22 / 73 / 5 | 77 / 15 / 8 | 17 / 82 / 1 |

SEntFiN and Mendeley treat launches and partnerships as neutral; Investing.com, 40% of the headline training data, treats them as positive.

#### 12.8.2 Agreement Check With Rule v3

**Setup:** 100 random headlines per training dataset (seed 45, 400 in total, shuffled, dataset names hidden) were labelled by Sonnet 5.5 under rule v3, in 4 batches of 100. Each dataset's own labels were then compared with Sonnet's. Files: `app_labels/agreement_check/` (`key.csv` holds the dataset labels, `labels_sonnet_*.csv` the first run, `labels_sonnet_v2_*.csv` the second).

The first run used a draft of rule v3 that judged only the company and listed market commentary as neutral, so stated market moves such as "Gold declines before Fed meeting" became neutral (Sonnet: 69% neutral vs 43% in the dataset labels). The rule was corrected back to the Section 11 wording ("company, asset or market", a stated price move counts), the 400 headlines were relabelled once, and the rule was then frozen.

| Dataset | Agreement, draft rule | Agreement, rule v3 [95% CI] | Kappa | SEntFiN − dataset [95% CI] |
|---|---|---|---|---|
| SEntFiN | 0.72 | **0.86** [0.79, 0.92] | 0.79 | — |
| Mendeley | 0.64 | 0.79 [0.71, 0.86] | 0.66 | +0.07 [−0.04, +0.17] |
| Investing.com | 0.64 | 0.74 [0.66, 0.82] | 0.60 | +0.12 [+0.01, +0.23] |
| Canadian | 0.62 | 0.61 [0.52, 0.71] | 0.24 | +0.25 [+0.13, +0.36] |

- **Rule v3 is close to SEntFiN's human convention** (0.86, about what Sonnet scored on SEntFiN in Section 11.4).
- **Only 1 of 400 headlines flipped direction** (positive vs negative). All other differences concern where neutral ends.
- **Canadian differs systematically:** 34 of its 49 positives are small-company press releases ("Announces Completion of Resource Estimate", "Receipt of $1.3 Million Payment") that rule v3 calls neutral. Investing.com's disagreements go both ways and look partly like label noise.
- **Not acted on:** a plan to drop Canadian, label all 15,142 Alpaca headlines with Sonnet and retrain was dropped. Canadian is only 4.5% of the headline data (1,504 of 33,108), and the author chose to settle the app convention first.

#### 12.8.3 Rule v4: the App Convention

After seeing the v3 results (Section 12.9), the author chose a positive-leaning convention for the app, written down as rule v4 before the v4 labels were made:

- **Positive:** any growth, business-development or shareholder-friendly news regardless of size (launches, partnerships, joining consortia, expansions, investments, stakes bought, contracts, awards, CSR initiatives, approvals, dividends, buybacks, buy ratings), price-target changes unless a cut is stated, results unless a miss is stated, rising prices.
- **Negative:** stated bad news (misses, cuts, downgrades, lawsuits, outages, recalls, impairments, paused projects, falling prices), the same as rule v3.
- **Neutral:** only procedural items with no business action and no direction: filings and holdings disclosures, insider sales, conferences and dates, executive and board changes, hold ratings, commentary with no direction.

Against v3, 82 of the 108 v3-neutral headlines become positive under v4. The two versions agree on all positive and almost all negative headlines.

**Why this convention is a choice, not a correction:** v3 matches SEntFiN's human labels better (Section 12.8.2), while v4 matches the convention the headline-trained models learned, mainly from Investing.com. It also makes most company news non-neutral, which weakens the "something material happened" meaning of |S| in the volatility model (Section 9.14). The author chose v4 for the app.

### 12.9 Results on the Alpaca Headlines

Macro-F1 (seed 45):

| Model | Trained on | v1 | v2 | v3 | **v4 (app)** |
|---|---|---|---|---|---|
| BERT-base | headlines | 0.496 | 0.662 | 0.526 | 0.628 |
| FinBERT-pretrain | headlines | 0.485 | 0.666 | 0.525 | 0.651 |
| FinBERT-tone | headlines | 0.493 | **0.669** | 0.515 | 0.646 |
| RoBERTa-base | headlines | 0.429 | 0.583 | 0.491 | 0.677 |
| **DeBERTa-v3-base** | **headlines** | 0.505 | 0.646 | 0.502 | **0.748** |
| DeBERTa-v3-base | E (PB+TW) | **0.690** | 0.618 | **0.765** | 0.452 |
| LLM majority vote (Section 11.7) | — | 0.857 | not scored | not scored | not scored |

On v4 (23 negative, 105 positive, 22 neutral), each headline model against the E DeBERTa (paired bootstrap, 2,000 resamples):

| Model | Macro-F1 | Accuracy | Predicted neg / pos / neu | − E DeBERTa [95% CI] |
|---|---|---|---|---|
| **DeBERTa headlines** | **0.748** | **0.820** | 25 / 97 / 28 | **+0.296** [+0.191, +0.394] |
| RoBERTa headlines | 0.677 | 0.747 | 22 / 90 / 38 | +0.225 [+0.130, +0.316] |
| FinBERT-pretrain headlines | 0.651 | 0.693 | 22 / 75 / 53 | +0.200 [+0.110, +0.285] |
| FinBERT-tone headlines | 0.646 | 0.680 | 24 / 71 / 55 | +0.194 [+0.118, +0.271] |
| BERT-base headlines | 0.628 | 0.660 | 26 / 71 / 53 | +0.177 [+0.084, +0.264] |
| DeBERTa E (PB+TW) | 0.452 | 0.380 | 22 / 21 / 107 | — |

**Findings:**

1. **The winner on the app headlines is decided by the convention.** Under v3 the E DeBERTa wins by 0.263 [0.154, 0.367]; under v4 it loses by 0.296 [0.191, 0.394]. Under v2 the two tie.
2. **Each model reproduces the convention of its training data.** The E DeBERTa learned "neutral unless an effect is stated" from PhraseBank and Twitter and predicts 107 of 150 as neutral (v3 has 108). The headline DeBERTa learned "company news is positive", mainly from Investing.com, and predicts 97 positive (v4 has 105).
3. **Under v4 every headline model beats the E DeBERTa,** and the headline DeBERTa is the best of them, so the validation-based choice of DeBERTa over RoBERTa (Section 12.4) and the app result agree.
4. **All models remain below the 0.90 target.** The labels are AI-made and only 150 headlines, so the 95% intervals are about ±0.1.

### 12.10 Full Comparison: Headline DeBERTa vs E DeBERTa

Macro-F1 on every test set, headline DeBERTa (H) − E DeBERTa (E), paired bootstrap:

| Test set | n | Labels | E | H | H − E [95% CI] |
|---|---|---|---|---|---|
| Headline test | 4,967 | mixed | 0.749 | **0.850** | **+0.101** [+0.089, +0.113] |
| • SEntFiN | 1,429 | 3 humans | 0.816 | **0.884** | **+0.068** [+0.049, +0.088] |
| • Mendeley | 1,355 | unknown | 0.798 | **0.855** | **+0.058** [+0.037, +0.079] |
| • Investing.com | 1,955 | unknown | 0.674 | **0.815** | **+0.141** [+0.119, +0.163] |
| • Canadian | 228 | "manually validated" | 0.430 | **0.635** | **+0.206** [+0.097, +0.351] |
| • without Canadian | 4,739 | mixed | 0.755 | **0.854** | **+0.099** [+0.088, +0.111] |
| PhraseBank test | 726 | 16 humans | **0.871** | 0.804 | **−0.066** [−0.096, −0.036] |
| Twitter test | 2,388 | humans | **0.875** | 0.738 | **−0.137** [−0.156, −0.119] |
| FiQA ±0.05 | 1,171 | score threshold | 0.563 | **0.584** | **+0.022** [+0.002, +0.042] |
| FiQA 0 | 1,171 | score threshold | 0.518 | 0.532 | +0.014 [−0.001, +0.030] |
| FiQA ±0.10 | 1,171 | score threshold | 0.605 | **0.633** | **+0.028** [+0.006, +0.050] |
| Alpaca v1 | 150 | AI-assisted | **0.690** | 0.505 | **−0.185** [−0.289, −0.076] |
| Alpaca v2 | 150 | Claude | 0.618 | 0.646 | +0.028 [−0.083, +0.138] |
| Alpaca v3 | 150 | Sonnet, rule v3 | **0.765** | 0.502 | **−0.263** [−0.367, −0.154] |
| **Alpaca v4** | 150 | **Sonnet, rule v4 (app)** | 0.452 | **0.748** | **+0.296** [+0.191, +0.394] |

Share predicted neutral (true share in brackets): headline test E 50% / H 35% (40%); Investing.com E 52% / H 25% (30%); PhraseBank E 56% / H 61% (59%); Twitter E 61% / H 48% (66%); Alpaca E 71% / H 19% (v3 72%, v4 15%).

- **The headline DeBERTa wins on all headline sets and on the app headlines under v4.**
- **The E DeBERTa wins on PhraseBank and Twitter,** the text types it was trained on and that the app does not score.

### 12.11 App Model Decision

**Decision:** under the app convention (rule v4), the headline-trained DeBERTa (`models/deberta-v3-base_headlines_seed45_cw_ls0.1`) becomes the app's sentiment model, replacing the scenario E model.

- **For:**
  - It is the best model on the app headlines under v4 (0.748, +0.296 over E) and on the headline test (+0.101), including the human-labelled SEntFiN part (+0.068).
  - It is also the model selected by validation macro-F1 among the headline models.
- **Against and open:**
  - The app convention was chosen after the results were seen, and it matches the headline model's training convention. Under rule v3, which agrees better with SEntFiN's human labels, the E DeBERTa would be the app model.
  - The Alpaca labels are AI-made (Sonnet 5.5) and only 150 headlines.
  - The volatility results in Section 9 used S from the E DeBERTa. The headline DeBERTa makes S much more positive, so the small QLIKE gain from S (Section 9.13) has to be re-run with the new model before it can be claimed for the app.
  - Single seed.

### 12.12 Next Steps

1. Re-run the Chronos-2 evaluation (Section 9) with S from the headline DeBERTa.
2. The author labels the 50 headlines in `app_labels/my_labels_50_again.xlsx` under rule v4, as a human check of the v4 labels.
3. Confirm the headline DeBERTa on seeds 42 and 43.
