#!/usr/bin/env python3
"""Adds the Test.java.ftl of an adapter to a generated project.

The plugin does not generate adapter tests, so CI renders the ones that prove the
behavior of the adapter. It only knows packageName and adapterName, raw strings
(${r"..."}) and ?lower_case; it fails on any other expression.

Usage: render-test.py <adapter-dir> <project> <adapter-name> <class-suffix>
"""
import re
import sys
from pathlib import Path

adapter, project, name, suffix = Path(sys.argv[1]), Path(sys.argv[2]), sys.argv[3], sys.argv[4]

sources = [p for p in project.rglob(f"{name}{suffix}.java") if "build" not in p.relative_to(project).parts]
if len(sources) != 1:
    sys.exit(f"Expected one {name}{suffix}.java, found {len(sources)}")
package = re.search(r"^package (.+);", sources[0].read_text(encoding="utf-8"), re.M).group(1)

RAW = "\0"  # marks a ${ that belongs to Java, not to FreeMarker
text = (adapter / "Test.java.ftl").read_text(encoding="utf-8")
text = re.sub(r'\$\{r"(.*?)"\}', lambda raw: raw.group(1).replace("${", RAW), text)
for expression, value in (
    ("${packageName}", package),
    ("${adapterName?lower_case}", name.lower()),
    ("${adapterName}", name),
):
    text = text.replace(expression, value)
unknown = re.findall(r"\$\{.*?\}|</?[#@]\w+", text)
if unknown:
    sys.exit(f"{adapter}/Test.java.ftl uses expressions this script does not know: {unknown}")

target = Path(str(sources[0]).replace("/src/main/java/", "/src/test/java/")).with_name(f"{name}{suffix}Test.java")
target.parent.mkdir(parents=True, exist_ok=True)
target.write_text(text.replace(RAW, "${"), encoding="utf-8")
print(target)
