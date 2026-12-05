# Robustness Report: Financial Sentiment Models

Source: all multi-seed run outputs in `main.ipynb` (5 models × 2 losses × 5 PhraseBank seeds + 3 Twitter seeds = 80 runs). Duplicate seed-42 runs appearing in more than one cell were identical, so they are counted once.

## Recommendation

**DeBERTa-v3-base with class-weighted cross-entropy** is the most robust model. It has the highest macro-F1 averaged over all test sets and the lowest seed variance among the strong models. It is also the configuration that the proposal's selection rule (best validation macro-F1) picks on both PhraseBank and Twitter, so the choice does not rely on test scores.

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

## 1. Overall Ranking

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

### Seed SD per Test Set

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

## 2. Why DeBERTa-v3-base Is the Most Robust

- **Highest average.** It scores 0.701 on the 4-set average and 0.613 on the 8-set average. For the models trained on Twitter, it leads at all three FiQA thresholds.
- **Most stable of the strong models.** Its Mean SD is 0.0070, compared with 0.0096–0.0104 for RoBERTa-base. RoBERTa-base weighted varies a lot on FiQA from the B models (SD 0.0152).
- **Validation agrees.** DeBERTa-v3-base weighted has the highest validation macro-F1 on both PhraseBank (0.877) and Twitter (0.875).
- **Negative class.** It is best or near-best on Negative F1, the most relevant class for risk monitoring: 0.881 on PhraseBank and 0.841 on Twitter. RoBERTa-base standard is slightly higher on PhraseBank (0.895).

## 3. Lowest Variance Is Not the Same as Most Robust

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

### Per-Seed Score (Seeds 42–44, Shared by Both Scenarios)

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

## 4. Class-Weighted vs Standard Cross-Entropy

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

## 5. DeBERTa-v3-base vs RoBERTa-base

The two are close. DeBERTa-v3-base leads by about 0.005–0.008, roughly one seed SD, and the per-seed ranges barely overlap (DeBERTa-v3-base 0.693–0.705, RoBERTa-base 0.688–0.697). RoBERTa-base is better on the PhraseBank test itself (0.877 vs 0.870). DeBERTa-v3-base's lead comes from Twitter and from generalising Twitter to FiQA.

**Conclusion:** DeBERTa-v3-base is the most robust model overall. RoBERTa-base is a close second and the best in-domain on PhraseBank.

## 6. FiQA Threshold Sensitivity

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

## 7. Domain Pretraining (Research Question 1)

FinBERT-tone beats BERT-base-uncased on FiQA from the A models (0.431 vs 0.358 weighted), so domain pretraining helps out-of-domain transfer from PhraseBank. FinBERT-pretrain is roughly level with BERT-base-uncased. Neither FinBERT variant beats the newer general models (DeBERTa-v3-base, RoBERTa-base) on any test set.

## 8. Overfitting Analysis

Source: the per-epoch Trainer tables for all 80 runs. Train metrics are measured on the full train set in eval mode (dropout off) after each epoch. The selected checkpoint is the epoch with the best val macro-F1.

Metrics:

- **F1 gap @best:** train macro-F1 minus val macro-F1 at the selected epoch. This is the overfitting of the model that is actually used.
- **F1 gap @last:** the same gap at epoch 5.
- **Val loss rise:** final val loss minus the lowest val loss. A positive value means val loss climbed back up while train loss kept falling.
- **Loss comparisons:** loss values are only comparable within the same loss type. Weighted CE inflates the loss scale, especially on Twitter.

### 8.1 Train–Validation Gap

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

### 8.2 Validation–Test Gap (In-Domain)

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

### 8.3 In-Distribution vs Out-of-Distribution Gap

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

### 8.4 Overfitting Conclusion

DeBERTa-v3-base and RoBERTa-base have the smallest train–val gap (about 0.10), no val-test gap, and the best OOD retention (about 60%). This confirms the robustness ranking in Sections 1–2. The FinBERT variants overfit the most: they memorise fastest, their val loss climbs back the most, and they keep only about 50–55% of their performance on FiQA.

All models would benefit from attention to calibration if their probabilities are used as a risk signal, because val loss bottoms out around epoch 2 while F1-based selection picks epoch 4–5.

## 9. Caveats

- **FiQA drives the variance.** FiQA from the A models has the largest SD for every model (up to 0.025). FiQA's Neutral class is only about 4% of samples at ±0.05, as already noted in the proposal.
- **Twitter has only 3 seeds,** so its SDs are rough estimates. Treat differences below about 0.005 as ties.
- **One fixed data split.** Variance reflects seed only (initialisation and data order), not resampling of the data.
- **Test scores are for reporting.** Model and loss selection follows validation macro-F1, as the proposal specifies.
- **Train metrics in Section 8 are in eval mode** (the full train set scored after each epoch with dropout off). They are higher than running training-mode metrics would be, so the absolute train–val gaps are slightly larger than a training-mode measurement would show.
- **Loss values are not comparable across loss types.** Compare val loss rise and loss gaps only between runs with the same loss type.
