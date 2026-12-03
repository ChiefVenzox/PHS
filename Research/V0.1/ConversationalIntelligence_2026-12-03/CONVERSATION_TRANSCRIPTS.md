# Actual engine-generated transcripts

The following lines were obtained by executing the same Swift engine; they are not illustrative answers. The first block runs the interactive CLI as a child process with real stdin and stdout.

```text
PHS V0.1 experimental text interface. /help for commands; responses are reported or unresolved, not independently established truth.
PHS [control]: development on
PHS [reported]: recorded user observation
PHS [reported-from-user-observation]: Luna
PHS [exit]: session ended
```

The second block invokes the engine command handler on synthetic input. These strings are not private user conversation.

```text
USER: What is Ali'nin kedisi?
PHS [unresolved]: unresolved: unsupported question grammar
USER: /development on
PHS [control]: development on
USER: /learn Ali'nin kedisi Mavi.
PHS [reported]: recorded user observation
USER: Ali'nin kedisi nedir?
PHS [reported-from-user-observation]: Mavi
USER: /learn Mavi's color is blue.
PHS [reported]: recorded user observation
USER: /ask Ali|kedi|color
PHS [reported-from-user-observation]: blue
USER: /status
PHS [status]: G=G-conversation-1 fact-revision=2 active-facts=2 references=4 development=true predicted-success=unknown
USER: /exit
PHS [exit]: session ended
```
