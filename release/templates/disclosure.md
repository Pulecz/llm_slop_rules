# The disclosure line, for a change sent to somebody else's project

For an issue, a pull request or a mail to a project that is not yours. The owner writes the text;
this line is the one fact it must state:

```text
Disclosure: <model> wrote this change; <public name> reviewed it and tested it by <how>.
```

- `<model>` is the model in the commit's `Co-Authored-By` trailer, for example Claude Opus 5.6.
- `<how>` is what was really run, for example "running the test suite and playing ten albums". If
  nothing was tested or reviewed, it is not sent.
- Where the project has its own form (a trailer such as `Assisted-by:`, a checkbox, a policy page),
  that form is filled in as well. A project that refuses LLM-written changes gets a report without
  code, or nothing.
- An issue that only reports a problem says instead: "Disclosure: <model> helped find this;
  <public name> reproduced it by <how>."
