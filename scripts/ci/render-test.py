#!/usr/bin/env python3
"""Renders the Test.java.ftl of an adapter, from stdin to stdout.

The plugin does not generate adapter tests, so CI renders the ones that prove the
behavior of the adapter. It only knows packageName and adapterName, raw strings
(${r"..."}) and ?lower_case; it fails on any other expression.

Usage: render-test.py <package> <adapter-name> < Test.java.ftl > NameTest.java
"""
import re
import sys

package, name = sys.argv[1:3]

RAW = "\0"  # marks a ${ that belongs to Java, not to FreeMarker
text = re.sub(r'\$\{r"([^"]*)"\}', lambda raw: raw.group(1).replace("${", RAW), sys.stdin.read())
for expression, value in (
    ("${packageName}", package),
    ("${adapterName?lower_case}", name.lower()),
    ("${adapterName}", name),
):
    text = text.replace(expression, value)
unknown = re.findall(r"\$\{[^}]*\}|</?[#@]\w+", text)
if unknown:
    sys.exit(f"The template uses expressions this script does not know: {unknown}")
sys.stdout.write(text.replace(RAW, "${"))
