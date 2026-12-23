"""Adds translated release notes to the newest entry of a Sparkle feed.

usage: localize_appcast.py appcast.xml release-notes/v2.0.0

Every "<prefix>.<language>.md" becomes a <description xml:lang="…"> next to the
English one written by generate_appcast; Sparkle shows the best match.
"""
import glob
import re
import sys

feed, prefix = sys.argv[1:]
xml = open(feed, encoding="utf-8").read()
end = xml.index("</description>") + len("</description>")
indent = re.search(r"\n([ \t]*)<description", xml).group(1)

# Without a language the first entry would count for every reader.
xml = xml.replace("<description ", '<description xml:lang="en" ', 1)
end += len('xml:lang="en" ')

added = ""
for path in sorted(glob.glob(glob.escape(prefix) + ".*.md")):
    language = path.rsplit(".", 2)[1]
    notes = open(path, encoding="utf-8").read().strip().replace("]]>", "]]]]><![CDATA[>")
    added += f'\n{indent}<description xml:lang="{language}" sparkle:format="markdown"><![CDATA[{notes}]]></description>'
    print("added", language)

open(feed, "w", encoding="utf-8").write(xml[:end] + added + xml[end:])
