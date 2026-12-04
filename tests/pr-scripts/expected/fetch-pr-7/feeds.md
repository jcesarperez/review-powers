# Feeds for acme/hotel-api#7

## Inline review comments (4 in 3 threads: 2 open, 1 resolved, 1 outdated)

### thread PRRT_aaa · src/rates/rate.ts:12 · resolved
- id 101 · bob:
  The discount applies twice when `groupSize` is 0.
- id 102 · alice (reply):
  Good catch,
  fixing.

### thread PRRT_bbb · src/rates/discount.ts:40 · open · outdated
- id 103 · coderabbitai[bot]:
  **Potential issue**
  
  Rounding loses a cent.

### thread PRRT_ccc · src/keep.ts:3 · open
- id 104 · sonar-ci [bot]:
  Unused import.

## Conversation comments (2)

- id 201 · carol:
  Does this need a migration?
- id 202 · github-actions[bot]:
  Coverage 81%

## Review bodies (2 reviews, 1 with a body)

- id 301 · bob · CHANGES_REQUESTED:
  See the inline comment.
- id 302 · coderabbitai[bot] · COMMENTED (no body; see inline)
