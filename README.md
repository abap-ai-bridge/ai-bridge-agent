# ABAP AI Bridge: Agent

An ABAP program asks a language model, and the model uses tools of the ABAP system to answer. The tools come from [ai-bridge-base](https://github.com/abap-ai-bridge/ai-bridge-base) and run with the authorizations of the user, every call is checked and audited. This is the opposite direction of [ai-bridge-mcp](https://github.com/abap-ai-bridge/ai-bridge-mcp), where an AI client calls into ABAP.

**Status:** in development, not for production. Runs on ABAP Platform 2023 with Claude: a user only gets the data their roles allow, and without `ZAIB_PROC` no model is called. The OpenAI format is only covered by unit tests, it has not been used with the real API. The maintenance app for connections, models and processes is new: its unit tests are green on ABAP Platform 2023, its user interface in the browser and users with restricted authorizations are not tested yet. All repositories: [overview](https://github.com/abap-ai-bridge/ai-bridge-base#repositories).

**Data leaves the system:** questions and tool results go to the model provider. There is no data filter yet, use demo data only.

| Package | Language version | Content |
| --- | --- | --- |
| `ZAIB_AGENT_CORE` | ABAP Cloud | process, loop, Anthropic Messages, OpenAI Responses |
| `ZAIB_AGENT_ADMIN` | ABAP Cloud | maintenance app for connections, models and process settings (RAP, Fiori elements) |
| `ZAIB_AGENT_ONPREM` | Standard ABAP | SM59 destination, encrypted API key, two reports |

Standard ABAP is needed because S/4HANA 2023 has no released class that supplies an HTTP destination.

**Update from a version before January 2027:** authorization object `ZAIB_CONN`, authorization field `ZAIB_CNAM` and data element `ZAIB_AUTH_CONN` are in `ZAIB_AGENT_CORE` now, because the maintenance app needs them too. Change their package from `ZAIB_AGENT_ONPREM` to `ZAIB_AGENT_CORE` before the next pull.

## Configuration

| Level | Table | Content | Transport |
| --- | --- | --- | --- |
| Connection | `ZAIB_LLM_CONN` | `API_FORMAT` `A` Anthropic or `O` OpenAI, destination, `AUTH_MODE` `K` own API key or `D` the destination signs in | no, per system |
| API key | `ZAIB_LLM_KEY` | encrypted with SSF, only through report `ZAIB_LLM_KEY_SET` | no, per system |
| Model | `ZAIB_LLM_MODEL` | alias such as `STANDARD`, model ID, `MAX_OUTPUT`, `EFFORT` | no, per system |
| Process | `ZAIB_ACCESS` with `KIND = 'P'`, `ZAIB_ACC_TOOL`, `ZAIB_PROCESS` | instructions, tools, model alias, `MAX_STEPS`, `MAX_TOKENS` | yes |

- `EFFORT` is passed on to the provider. For OpenAI set it for every reasoning model: only then the reasoning travels with the conversation, which is necessary because nothing is stored there (`store: false`).
- Whoever may develop in the system can read an API key with code. Use one key per system and a spending limit at the provider.

## Maintenance app

Step-by-step guide for the people who maintain the settings: [docs/maintenance-app.md](docs/maintenance-app.md).

Publish the service binding `ZUI_AIB_AGENT_O4` in ADT and open the *Preview* of `Connection`, `Model` or `Process`. A process itself, with its instructions and tools, is an access point of kind process in the [maintenance app of the tool base](https://github.com/abap-ai-bridge/ai-bridge-base#maintenance-app). Here it only gets its model and limits.

The labels are in English and German, the language of the logon decides. For all other languages the app is in English. Messages of the checks are in English only.

| Who may change what | Authorization with activity 02 |
| --- | --- |
| connections and their models | `ZAIB_CONN` for the connection |
| model and limits of a process | `ZAIB_ACC` for the process |

- Whoever may do this decides where the data of the processes goes and what a run may cost.
- An API key only works for the destination and path for which it was entered. After a change of either, enter it again with `ZAIB_LLM_KEY_SET`. **Keys from before this version must be entered again once.**
- Model and limits of a process are customizing: the app records them in a transport request and changes nothing in a client that is closed for customizing. It works like the [app of the tool base](https://github.com/abap-ai-bridge/ai-bridge-base/blob/main/docs/maintenance-app.md#transport-requests). Recording has worked on ABAP Platform 2023, importing such a request into another system has not been tried yet. The behavior definition has `strict` instead of `strict ( 2 )`, because SAP's transport API commits while saving and `strict ( 2 )` forbids that. Connections and models belong to one system and are not recorded.

## Setup

1. Install with the [abapgit-installation-kit](https://github.com/brandeis-consulting/abapgit-installation-kit), entry repository `https://github.com/abap-ai-bridge/ai-bridge-agent`, root package for example `ZAIB`. Start `ZCL_AIB_AGENT_SETUP` with F9 in ADT, it writes the connection `ANTHROPIC` and the model alias `STANDARD`.
2. **SSF application:** in SE16 create an entry in `SSFAPPLIC` with `APPLIC` `ZAIB` and an `X` in `B_TOOLKIT`, `B_FORMAT`, `B_PAB`, `B_PROFID`, `B_PROFILE`, `B_ENCRALG` and `B_DISTRIB`. In transaction SSFA (or SM30, view `VSSFARGS`) create an entry for `ZAIB` and leave the security product empty: SAP then proposes `SAPSECULIB`, format, profile and address book. Only replace the encryption algorithm `DES-CBC` with AES 256 from the value help.
3. **Key pair:** in STRUST create the PSE of the SSF node for `ZAIB` with algorithm RSA.
4. **Destination:** in SM59 create `ZAIB_ANTHROPIC`, type G, host `api.anthropic.com`, port 443, no path prefix, no logon, SSL active with *SSL Client (Anonymous)*. In STRUST the root certificate of the host must be in that PSE. The connection test must return an HTTP status, 404 is fine.
5. **API key:** start report `ZAIB_LLM_KEY_SET` with connection `ANTHROPIC`. Needs `ZAIB_CONN` with activity 02.
6. **Run:** start report `ZAIB_AGENT_RUN` with a process and a question. With [ai-bridge-demo](https://github.com/abap-ai-bridge/ai-bridge-demo) for example process `DEMO_AGENT` and `Which orders does customer 17 have?` The user needs `ZAIB_PROC` with activity 16 for the process and `ZAIB_TOOL` for its tools.

Own programs call `zcl_aib_agent_onprem=>create( )->run( process = ... input = ... )`.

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

## Development

Needs Node.js 24, no SAP system:

```
npm ci
npm run lint   # package dependencies, Standard ABAP, then core and maintenance app against ABAP Cloud
npm run unit   # ABAP Unit tests of the core, transpiled to JavaScript
```

`ZAIB_AGENT_ONPREM` calls SAP functions and can only be tested in the system. The maintenance app has its tests in `ZCL_AIB_AGENT_ADMIN_TEST`, they need the system because of RAP.

## License

Apache License 2.0
