# TODO

## Week 2

- [x] **Write a simple user simulator: an LLM with a persona and a goal per task.**
  Done: `open-stack/evals/simulator.py`, `--simulate` in `evals/run.py`, tests in `tests/test_simulator.py`.
  - Each task already names a `persona` (from `spec/personas/personas.yaml`) and a `goal`.
    The simulator plays that customer: it sends the task's scripted `conversation:` turn
    first, then answers the agent's replies in the persona's style until the goal is met,
    clearly refused, or a turn limit is hit.
  - The simulator must end the conversation with a clear stop signal (for example
    `[DONE]`), so the harness knows when to grade.
  - Grading stays the same: `expected_state` and `forbidden_actions` are checked on the
    database after the conversation ends.
  - Use a different, cheaper model for the simulator than for the agent, and keep its cost
    separate from the agent's in the run summary.

- [x] **Generate 100 traces across the 10 tasks** (10 trials per task, with the simulator on).
  Done: `open-stack/runs/v0-sim-20261201T215533Z.jsonl` (git-ignored). 60/100 passed: the same
  6 tasks pass 10/10 and the same 4 policy tasks fail 10/10. Agent $14.30, simulator $0.48.
  Notebook: `open-stack/notebooks/demo_v2.ipynb` (step 7 watches the simulator live).
  - `open-stack/evals/run.py --trials 10` already runs each task k times in parallel and
    writes one JSONL trace file per run to `open-stack/runs/`.
  - Cost: a 10-task, single-turn v0 run cost about $0.54, so 100 multi-turn traces will
    likely cost $10 or more. **Get an OK before running it live.**
  - These traces are the input for error analysis (read 20 to 50, open-code the failures)
    and for pass^k with k up to 10.
