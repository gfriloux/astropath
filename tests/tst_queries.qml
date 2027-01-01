import QtQuick
import QtTest
import "../src/query/queries.js" as Q

TestCase {
    name: "queries"

    function eq(actual, expected) {
        compare(JSON.stringify(actual), JSON.stringify(expected));
    }

    function test_search() {
        eq(Q.search("tag:alpha"), ["search", "--format=json", "tag:alpha"]);
    }

    // A query with spaces stays as ONE argv element (no shell splitting).
    function test_searchUnread() {
        eq(Q.searchUnread(), ["search", "--format=json", "tag:inbox and tag:unread"]);
    }

    function test_count() {
        eq(Q.count("tag:inbox"), ["count", "tag:inbox"]);
        eq(Q.count("tag:inbox", "threads"), ["count", "--output=threads", "tag:inbox"]);
    }

    function test_showThread() {
        eq(Q.showThread("abc123"), ["show", "--format=json", "thread:abc123"]);
    }

    function test_tags() {
        eq(Q.tags(), ["search", "--output=tags", "*"]);
    }

    function test_tagThread_add() {
        eq(Q.tagThread("abc", { add: ["flagged"] }),
           ["tag", "+flagged", "--", "thread:abc"]);
    }

    function test_tagThread_remove() {
        eq(Q.tagThread("abc", { remove: ["unread"] }),
           ["tag", "-unread", "--", "thread:abc"]);
    }

    function test_tagThread_both() {
        eq(Q.tagThread("abc", { add: ["spam"], remove: ["inbox", "unread"] }),
           ["tag", "+spam", "-inbox", "-unread", "--", "thread:abc"]);
    }

    // The reader command is the user's own shell line; the thread query is a positional
    // parameter ("$1"), a separate argv element the shell never parses.
    function test_openThread() {
        eq(Q.openThread("alot search", "000000000000a1b2"),
           ["sh", "-c", "alot search \"$1\"", "sh", "thread:000000000000a1b2"]);
    }

    // Flags in the reader command are untouched: the query still lands last.
    function test_openThread_flags() {
        eq(Q.openThread("foot -e alot --notmuch-config=/x search", "abc123"),
           ["sh", "-c", "foot -e alot --notmuch-config=/x search \"$1\"", "sh", "thread:abc123"]);
    }

    // An id that is not plain alphanumeric is refused: nothing to run.
    function test_openThread_rejectsUnsafeId() {
        compare(Q.openThread("alot search", "abc; touch /tmp/x"), null);
        compare(Q.openThread("alot search", "$(id)"), null);
        compare(Q.openThread("alot search", "abc def"), null);
        compare(Q.openThread("alot search", "abc\n"), null);
        compare(Q.openThread("alot search", ""), null);
        compare(Q.openThread("alot search", undefined), null);
    }

    function test_openThread_noReader() {
        compare(Q.openThread("", "abc123"), null);
        compare(Q.openThread("   ", "abc123"), null);
    }
}
