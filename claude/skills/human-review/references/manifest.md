# `review.json` format

```json
{
  "title": "Config parser: reject oversized input",
  "repo": "my-project",
  "branch": "fix/config-length (a1b2c3d)",
  "summary": "One sentence on the whole change.",
  "checks": [{ "label": "ctest", "status": "pass" }],
  "overview": {
    "layers": [
      { "name": "Entry", "nodes": [{ "id": "main", "label": "main.c", "kind": "existing", "role": "Loads the config at startup" }] },
      { "name": "Core", "nodes": [{ "id": "parser", "file": "src/config.c", "role": "Parses the file" }] }
    ],
    "edges": [{ "from": "main", "to": "parser", "label": "config_load()" }],
    "flows": [{ "title": "Startup", "steps": ["main opens the file", "config_load checks the length"] }]
  },
  "files": [
    {
      "rank": 1,
      "path": "src/config.c",
      "risk": "High",
      "impact": "High",
      "status": "modified",
      "why": "Checks the length before copying input.",
      "risk_rationale": "A wrong bound allows a buffer overflow.",
      "focus": ["Check that the bound includes the terminating NUL."],
      "diff_file": "diffs/1.diff"
    }
  ]
}
```

- `title` and `files` are required. Each file needs `rank`, `path`, `risk`, `impact`, `why`, and either `diff_file` or `content_file`.
- `risk` is `Critical`, `High`, `Medium`, or `Low`. `impact` is `High`, `Medium`, or `Low`. `status` is `added`, `modified`, or `deleted`.
- Use `content_file`, such as `files/2.txt`, for an untracked file.
- `checks` lists only checks that really ran, with their real results.
- `overview` draws a diagram. Leave it out for one or two files. A node's `file` must match a `path` in `files`. Nodes outside the diff have a `kind` instead.
- The page saves comments in the browser under `repo` and `branch`. Keep both the same when you refresh a review.
