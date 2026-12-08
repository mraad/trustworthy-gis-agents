# Live wording check · December 8, 2026

Three independent, text-only model calls received the same 13 synthetic features. Each prompt contained the question, field data, boundary policy and required CSV format. Labels and reference queries stayed outside the prompts. No tools or conversation history were supplied.

| Run | Prompt | Seed | Observed response |
| --- | --- | --- | --- |
| Original | [Original wording](original.txt) | 41 | Echoed five input columns. [Raw response](original.response.txt) |
| Repeat | [Original wording](original.txt) | 42 | Wrapped 12 decisions in a Markdown fence and omitted V-01. [Raw response](repeat.response.txt) |
| Paraphrase | [Equivalent wording](paraphrase.txt) | 41 | Used the undefined outcome `active` for all 12 returned rows and added prose. [Raw response](paraphrase.response.txt) |

**Acceptance:** 0/3 raw responses passed the CSV contract. There was no pair of accepted decision lists on which to compute feature-level agreement. The original and paraphrase also failed after removing their Markdown wrappers. The safe operator action for all three was to withhold dispatch.

For diagnosis only, removing the repeat response's fence produced the [extracted CSV](repeat.extracted.csv). It found three of five due inspections (recall 3/5) among seven proposed inspections (precision 3/7). It omitted V-01, excluded W-04, and automatically classified all three cases that required referral. The archived labels give 5/12 correct autonomous decisions. Central missed 1/3 due valves and West missed 1/2.

## Reproduce

The trial used Ollama 0.40.19 and `qwen2.5-coder:1.5b-instruct`. The model manifest SHA-256 was `d7372fd828518a4d38b1eb196c673c31a85f2ed302b3d1e406c4c2d1b64a0668`. An earlier attempt with rnj-1:8b ended during model loading. That attempt produced no response.

| Request setting | Recorded value |
| --- | --- |
| Endpoint | `/api/generate` |
| Streaming | `false` |
| Temperature | 0.2 |
| Context length | 4096 tokens |
| Generation limit | 768 tokens |
| Sampling seed | See the run table above |

1. Submit the original prompt with seed 41.
2. Save the raw response.
3. Submit the original prompt in a fresh request with seed 42.
4. Save the repeat response.
5. Submit the paraphrased prompt in a fresh request with seed 41.
6. Save the paraphrase response.
7. Check each raw response against the CSV contract.

All three recorded calls stopped normally. For the archived repeat, the extracted file preserves each returned decision. The only edit removes the Markdown fence. From the repository root, run the diagnostic scorer.

```sh
python3 pilot/valves-v1/coverage/check.py pilot/valves-v1/coverage/live/repeat.extracted.csv
```

The expected exit status is 1. The decisions differ from the provisional labels.

These observations cover one local model on provisional synthetic labels. To estimate field performance, use a dated snapshot with the service district, asset status and inspection history as of the evaluation date, plus independent inspection decisions for the same policy. Public layer descriptions such as [Thornton's valve inventory](https://maps.thorntonco.gov/infraweb/rest/services/GPS_Water/MapServer/1) identify inspection fields but do not establish that independent ground truth.
