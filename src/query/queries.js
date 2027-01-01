.pragma library

// Argument (argv) construction for notmuch commands. Pure, testable functions.
// We return an argument array — never a shell line: the query (which may contain
// spaces) stays as ONE element, so there is no splitting and no shell injection.
// One exception, openThread(): the reading client is a shell line the user typed in the
// settings, so it does go through `sh -c` — but no data is ever pasted into that line.

// Unread threads in the inbox (see DESIGN.md: tag-only).
var UNREAD_QUERY = "tag:inbox and tag:unread";

// notmuch search 'query' → thread summaries as JSON.
function search(query) {
    return ["search", "--format=json", query];
}

function searchUnread() {
    return search(UNREAD_QUERY);
}

// notmuch search --output=tags '*' → every tag in the database (text, one per line).
// Used to discover the taxonomy (the rail's categories derive from it). No --format=json:
// the tags output is already a list of raw lines.
function tags() {
    return ["search", "--output=tags", "*"];
}

// notmuch count 'query' → integer. Optional output: "messages" (notmuch default) or "threads".
function count(query, output) {
    var args = ["count"];
    if (output)
        args.push("--output=" + output);
    args.push(query);
    return args;
}

// notmuch show 'thread:<id>' → thread tree as JSON (headers + body, for the snippet).
function showThread(threadId) {
    return ["show", "--format=json", "thread:" + threadId];
}

// notmuch tag +a -b -- 'thread:<id>' → tag mutation on a thread.
// ops = { add: [tags], remove: [tags] }. The "--" separates the ops from the query.
function tagThread(threadId, ops) {
    ops = ops || {};
    var args = ["tag"];
    (ops.add || []).forEach(function (t) {
        args.push("+" + t);
    });
    (ops.remove || []).forEach(function (t) {
        args.push("-" + t);
    });
    args.push("--");
    args.push("thread:" + threadId);
    return args;
}

// A notmuch thread id as astropath accepts it: plain alphanumeric (notmuch emits 16 hex
// digits). Anything else is refused before it gets near a command.
var THREAD_ID = /^[A-Za-z0-9]+$/;

// Reading client on 'thread:<id>' → argv for a detached launch, or null when there is
// nothing safe to run (no reader configured, or an id that is not a thread id).
// readerCommand is the user's own shell line (a command and its flags, e.g.
// "foot -e alot search"): `sh -c` parses it, and only it. The query is not concatenated
// into that line; it is the positional parameter "$1", a separate argv element the shell
// never parses, and the reader receives it as its last argument. The second "sh" is $0.
function openThread(readerCommand, threadId) {
    if (typeof readerCommand !== "string" || readerCommand.trim().length === 0)
        return null;
    if (typeof threadId !== "string" || !THREAD_ID.test(threadId))
        return null;
    return ["sh", "-c", readerCommand + ' "$1"', "sh", "thread:" + threadId];
}
