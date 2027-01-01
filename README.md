# ABAP AI Bridge: Agent

An ABAP program asks a language model, and the model uses tools of the ABAP system to answer. The tools come from [ai-bridge-base](https://github.com/abap-ai-bridge/ai-bridge-base) and run with the authorizations of the user, every call is checked and audited. This is the opposite direction of [ai-bridge-mcp](https://github.com/abap-ai-bridge/ai-bridge-mcp), where an AI client calls into ABAP.

**Status:** in development, not for production. Runs on ABAP Platform 2023 with Claude: a user only gets the data their roles allow, and without `ZAIB_PROC` no model is called. The OpenAI format is only covered by unit tests, it has not been used with the real API. All repositories: [overview](https://github.com/abap-ai-bridge/ai-bridge#all-repositories).

**Data leaves the system:** questions and tool results go to the model provider. A toolset can hide real values [behind placeholders](#placeholders-instead-of-real-data), this is off by default and has not been tried with a real model yet. Use demo data only.

| Package | Content |
| --- | --- |
| `ZAIB_AGENT_CORE` | process, loop, Anthropic Messages, OpenAI Responses |

The core is in ABAP 7.50 syntax and in ABAP Cloud. What depends on the system is in other repositories:

| Repository | Content |
| --- | --- |
| [ai-bridge-onprem](https://github.com/abap-ai-bridge/ai-bridge-onprem) | SM59 destination, encrypted API key, two reports. **Without it the agent cannot call a model**, one for ABAP Cloud does not exist yet |
| [ai-bridge-fiori](https://github.com/abap-ai-bridge/ai-bridge-fiori#app-for-connections-models-and-processes) | maintenance app for connections, models and process settings, from release 2023 on |

**Update from a version before this change:** package `ZAIB_AGENT_ADMIN` is in ai-bridge-fiori and `ZAIB_AGENT_ONPREM` in ai-bridge-onprem now. Move both **before the next pull**, otherwise abapGit offers to delete them, including the table with the API keys: [steps for the app](https://github.com/abap-ai-bridge/ai-bridge-fiori#move-from-the-older-repositories), [steps for destination and key](https://github.com/abap-ai-bridge/ai-bridge-onprem#move-from-ai-bridge-agent).

## Configuration

| Level | Table | Content | Transport |
| --- | --- | --- | --- |
| Connection | `ZAIB_LLM_CONN` | `API_FORMAT` `A` Anthropic or `O` OpenAI, destination, `AUTH_MODE` `K` own API key or `D` the destination signs in | no, per system |
| API key | `ZAIB_LLM_KEY` | encrypted with SSF, only through report `ZAIB_LLM_KEY_SET` | no, per system |
| Model | `ZAIB_LLM_MODEL` | alias such as `STANDARD`, model ID, `MAX_OUTPUT`, `EFFORT` | no, per system |
| Process | `ZAIB_ACCESS` with `KIND = 'P'`, `ZAIB_ACC_TOOL`, `ZAIB_PROCESS` | instructions, tools, model alias, `MAX_STEPS`, `MAX_TOKENS` | yes |

- `EFFORT` is passed on to the provider. For OpenAI set it for every reasoning model: only then the reasoning travels with the conversation, which is necessary because nothing is stored there (`store: false`).
- Whoever may develop in the system can read an API key with code. Use one key per system and a spending limit at the provider.

## Setup

Install the bridge with the [installation repository for your system](https://github.com/abap-ai-bridge/ai-bridge#which-edition-do-you-need), then follow the setup of [ai-bridge-onprem](https://github.com/abap-ai-bridge/ai-bridge-onprem#setup).

## Demos

[ai-bridge-demo](https://github.com/abap-ai-bridge/ai-bridge-demo#ask-from-abap) has sample data and four finished processes, among them `DEMO_AGENT`. It is not for production systems. **If your system still has the class `ZCL_AIB_AGENT_SCENARIOS` from an older version of this repository**, [move it](https://github.com/abap-ai-bridge/ai-bridge-demo#move-from-the-product) before the next pull, otherwise abapGit offers to delete it.

## What a run does

1. Checks `ZAIB_PROC`. A run costs money, the right to the tools is not enough.
2. Lists the tools of the process that the user may use. The model also gets the meaning of their result fields. A missing mandatory tool ends the run before the first model call.
3. Asks the model, runs the tools it wants, sends the results back, until it answers or a limit is reached.

Every end is a status: `S` answer, `N` not allowed, `M` mandatory tool missing, `D` configuration, `L` step limit, `T` token limit, `C` answer cut off, `R` declined by the model, `X` provider error.

- **Own transaction only.** A run commits and rolls back after every step. Never start it inside a transaction or a RAP handler.
- `ZAIB_LLM_RUN` logs every model call with user, model, tokens and outcome, but no prompts and no answers. `RUN_ID` is `TRACE_ID` in `ZAIB_AUDIT`, where the tool calls are, including their input.
- `MAX_TOKENS` is checked after each model call, so one call can exceed it.
- The run is synchronous and does not retry. Processes only read for now.

## Placeholders instead of real data

With [data protection](https://github.com/abap-ai-bridge/ai-bridge-base#data-protection) switched on in a toolset the model sees `CUSTOMER_K7M2QX` instead of a customer. It can pass the placeholder to other tools and use it in its answer. `RUN` puts the real values back into `TEXT`, for example `Miller (10001)`, and the audit has them too.

- The assignment exists only in memory and only for one run. The next run gets other placeholders.
- **What the person types goes to the provider as it is.** If your program knows which values are in the input, hand them over in `KNOWN_VALUES`, then they become placeholders too. This only happens if the process has a tool with data protection:

```abap
zcl_aib_agent_onprem=>create( )->run(
  process      = `MY_PROCESS`
  input        = `Which orders of Miller are late?`
  known_values = VALUE #( ( type = 'CUSTOMER' value = `10001` name = `Miller` ) ) ).
```

- Placeholders inside links stay as they are, otherwise a prepared link could carry real values away.
- Placeholders are pseudonyms, not anonymous data: who knows the business may still recognize a customer by amounts and dates.

## Development

Needs Node.js 24, no SAP system:

```
npm ci
npm run lint   # package dependencies, then ABAP Cloud and 7.50
npm run unit   # ABAP Unit tests of the core, transpiled to JavaScript
```

## License

Apache License 2.0
