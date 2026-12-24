#!/usr/bin/env bash
# Generates a project with the plugin and these templates, adds an entity, a use
# case and adapters, then builds it and runs its tests (ArchUnit included).
#
#   generate-and-build.sh --architecture hexagonal-single --paradigm reactive \
#     --plugin-version 1.4.0 --templates ./templates --out ./build/generated \
#     [--framework spring] [--only out:mongodb]
#
# Without --only every adapter listed in the framework index.json is generated
# into the same project. --only generates a single adapter (in:<name> or
# out:<name>) to prove it builds on its own.
#
# The plugin is resolved from mavenLocal first (a core build published with
# publishToMavenLocal), then from the Gradle Plugin Portal. `gradle` must be on
# the PATH to bootstrap the project; the generated wrapper runs everything else.
set -euo pipefail

framework=spring
only=""
while [[ $# -gt 0 ]]; do
  case "$1" in
    --architecture) architecture=$2; shift 2 ;;
    --paradigm) paradigm=$2; shift 2 ;;
    --framework) framework=$2; shift 2 ;;
    --plugin-version) plugin_version=$2; shift 2 ;;
    --templates) templates=$2; shift 2 ;;
    --out) out=$2; shift 2 ;;
    --only) only=$2; shift 2 ;;
    *) echo "Unknown option: $1" >&2; exit 2 ;;
  esac
done
: "${architecture:?--architecture is required}" "${paradigm:?--paradigm is required}"
: "${plugin_version:?--plugin-version is required}" "${templates:?--templates is required}" "${out:?--out is required}"

templates=$(cd "$templates" && pwd)
adapters_dir="$templates/frameworks/$framework/$paradigm/adapters"
name="$architecture-$paradigm${only:+-${only/:/-}}"
project="$out/$name"
logs="$out/logs/$name"
rm -rf "$project" "$logs"
mkdir -p "$project" "$logs"
project=$(cd "$project" && pwd)

cat > "$project/settings.gradle.kts" <<EOF
pluginManagement { repositories { mavenLocal(); gradlePluginPortal(); mavenCentral() } }
rootProject.name = "$name"
EOF
cat > "$project/build.gradle.kts" <<EOF
plugins { id("co.com.pragma.archetype-generator") version "$plugin_version" }
EOF
cat > "$project/.cleanarch.yml" <<EOF
templates:
  mode: developer
  localPath: $templates
  cache: false
EOF

results=()
failed=0

# step <label> <command...>: runs a step, logs it and records the result
step() {
  local label=$1; shift
  if "$@" > "$logs/$label.log" 2>&1; then
    results+=("$label=OK")
  else
    results+=("$label=FAIL")
    failed=1
    echo "::group::$name $label log"
    tail -n 80 "$logs/$label.log"
    echo "::endgroup::"
  fi
}

# GENERATE_DAEMON=1 reuses a Gradle daemon between steps: much faster on a laptop
daemon=--no-daemon
[[ -n ${GENERATE_DAEMON:-} ]] && daemon=-Dorg.gradle.daemon.idletimeout=60000
gw() { (cd "$project" && ./gradlew --console=plain "$daemon" "$@"); }

# Every optional standard, all together, when the plugin supports them (1.3.0+)
standards=$(sed -n 's/^ *- name: *"\{0,1\}\([a-z0-9-]*\).*/\1/p' "$templates/standards/index.yml" 2>/dev/null | paste -sd, -)
if [[ -n $standards ]] && ! gradle -p "$project" --console=plain --no-daemon help --task listStandards \
  > "$logs/standards-probe.log" 2>&1; then
  standards=""
fi

step init gradle -p "$project" --console=plain --no-daemon initCleanArch \
  --package=com.pragma.ci --architecture="$architecture" --paradigm="$paradigm" --framework="$framework" \
  ${standards:+--standards="$standards"}
if [[ $failed -ne 0 ]]; then
  echo "$name init=FAIL"
  exit 1
fi

# The project must keep using the plugin under test, not another version
uses_plugin() { grep -F "co.com.pragma.archetype-generator\") version \"$plugin_version\"" "$project/build.gradle.kts"; }
step version uses_plugin

# Plugins with DDD (1.2.0+) generate an aggregate in a bounded context, plus a
# value object and a domain event; older ones (TEST_RELEASED_PLUGIN) an entity
if gw help --task generateValueObject > "$logs/ddd-probe.log" 2>&1; then
  step entity gw generateEntity --name=Product --fields=name:String,price:Double --context=catalog
  step valueobject gw generateValueObject --name=Money --fields=amount:BigDecimal,currency:String --aggregate=Product
  step event gw generateDomainEvent --name=ProductPriceChanged --fields=productId:String,price:Double --aggregate=Product
else
  step entity gw generateEntity --name=Product --fields=name:String,price:Double
fi
# Several signatures: domain types, collections, JDK types and no return value
step usecase gw generateUseCase --name=CreateProduct \
  "--methods=execute:Product:product:Product|findById:Optional<Product>:id:UUID|findAll:List<Product>:minPrice:BigDecimal:page:int|delete:void:id:UUID"

# Plugins with typed operations (1.4.0+) generate the methods and routes asked for
typed=""
gw help --task generateUseCase > "$logs/typed-probe.log" 2>&1 || true
if grep -qF 'separated by |' "$logs/typed-probe.log"; then typed=1; fi
contains() { grep -rqF --include="$1" "$2" "$project" --exclude-dir=build || { echo "$1 does not contain: $2"; return 1; }; }
if [[ -n $typed ]]; then
  step usecase-signature contains '*CreateProductUseCase.java' 'delete(UUID id)'
fi

# Some adapters bring tests of their behavior (order, retries, lost messages) against
# an in-memory broker or queue: the build runs them
render_test() {
  local template=$1 class=$2 name=$3 source package target
  source=$(find "$project" -path '*/src/main/java/*' -name "$class.java")
  [[ -f $source ]] || { echo "Expected one $class.java, found: $source"; return 1; }
  package=$(sed -n 's/^package \(.*\);/\1/p' "$source")
  target="${source%%/src/main/java/*}/src/test/java/${source#*/src/main/java/}"
  target="${target%.java}Test.java"
  mkdir -p "$(dirname "$target")"
  python3 "$(dirname "${BASH_SOURCE[0]}")/render-test.py" "$package" "$name" < "$template" > "$target" || return 1
  echo "$target"
}
behavior_tests=()
behavior_test() {
  local dir=$1 type=$2 suffix=$3 name="Product${2//-/}"
  behavior_tests+=("$name${suffix}Test")
  step "$type-test" render_test "$adapters_dir/$dir/$type/Test.java.ftl" "$name$suffix" "$name"
}

input_adapter() {
  local type=$1 endpoints=()
  [[ $type == rest ]] && endpoints=("--endpoints=/products:POST:execute:Product:product:BODY:Product|/products/{id}:GET:findById:Product:id:PATH:UUID|/products:GET:findAll:List<Product>:minPrice:QUERY:BigDecimal:page:QUERY:int|/products/{id}/prices/{priceId}:PUT:execute:Product:product:BODY:List<Price>|/products/{id}:DELETE:delete:void")
  step "$type" gw generateInputAdapter --name="Product${type//-/}" --type="$type" --useCase=CreateProduct ${endpoints[@]+"${endpoints[@]}"}
  if [[ $type == kafka-consumer ]]; then behavior_test entry-points "$type" KafkaConsumer; fi
  if [[ $type == sqs-consumer && $paradigm == reactive ]]; then behavior_test entry-points "$type" SqsConsumer; fi
  if [[ $type == rest && -n $typed ]]; then
    step rest-routes contains 'Productrest*.java' '"/products/{id}/prices/{priceId}"'
  fi
}
output_adapter() {
  local type=$1
  step "$type" gw generateOutputAdapter --name="Product${type//-/}" --entity=Product --type="$type"
  if [[ $type == kafka-producer ]]; then behavior_test driven-adapters "$type" KafkaProducer; fi
}

if [[ -n $only ]]; then
  case "${only%%:*}" in
    in) input_adapter "${only#*:}" ;;
    out) output_adapter "${only#*:}" ;;
    *) echo "--only must be in:<name> or out:<name>" >&2; exit 2 ;;
  esac
else
  for type in $(jq -r '.adapters[].name' "$adapters_dir/driven-adapters/index.json"); do output_adapter "$type"; done
  for type in $(jq -r '.adapters[].name' "$adapters_dir/entry-points/index.json"); do input_adapter "$type"; done
fi

# Quality gates of the generated project that need network or take minutes are
# covered by their own jobs, not here.
step build gw build -x pitest -x dependencyCheckAnalyze

# A test in the wrong place would leave the build green without running
tests_ran() {
  local test report
  for test in "$@"; do
    report=$(find "$project" -path '*/build/test-results/*' -name "TEST-*.$test.xml")
    [[ -f $report ]] || { echo "$test did not run"; return 1; }
    grep -m 1 '<testsuite ' "$report"
  done
}
if [[ ${#behavior_tests[@]} -gt 0 ]]; then step behavior-tests-ran tests_ran "${behavior_tests[@]}"; fi

# A module nobody wrote a test for hides a broken test setup (no JUnit launcher, a
# dependency without version): run a trivial test in every module
modules_run_tests() {
  local modules module source probes=() status=0
  modules=$(find "$project" -mindepth 2 -name build.gradle.kts -not -path '*/build/*' -exec dirname {} \; | sort)
  [[ -n $modules ]] || modules=$project
  while IFS= read -r module; do
    source="$module/src/test/java/com/pragma/ci/ModuleProbeTest.java"
    mkdir -p "$(dirname "$source")"
    cat > "$source" <<'EOF'
package com.pragma.ci;

import static org.assertj.core.api.Assertions.assertThat;

import org.junit.jupiter.api.Test;

class ModuleProbeTest {

    @Test
    void runs() {
        assertThat(1 + 1).isEqualTo(2);
    }
}
EOF
    probes+=("$source")
  done <<< "$modules"
  gw test --continue --tests com.pragma.ci.ModuleProbeTest || status=1
  while IFS= read -r module; do
    if grep -qs '<testsuite .*tests="1" skipped="0" failures="0" errors="0"' \
      "$module/build/test-results/test/TEST-com.pragma.ci.ModuleProbeTest.xml"; then
      echo "${module#"$project"/}: runs tests"
    else
      echo "${module#"$project"/}: CANNOT RUN TESTS"
      status=1
    fi
  done <<< "$modules"
  rm -f "${probes[@]}"
  return $status
}
step modules-run-tests modules_run_tests

# Compiling is not enough: start the application and call it. Only the REST
# project can start alone; the other adapters need a database or a broker.
expect() {
  local want=$1 url=$2 got
  got=$(curl -s -o /dev/null -w '%{http_code}' "$url") || true
  echo "$url -> $got (expected $want)"
  [[ $got == "$want" ]]
}
starts() {
  local jar pid port=${RUN_PORT:-18080} ready="" status=0
  jar=$(find "$project" -path '*/build/libs/*' -name '*.jar' ! -name '*-plain.jar' -size +5M | head -n 1)
  [[ -n $jar ]] || { echo "No executable jar"; return 1; }
  java -jar "$jar" --server.port="$port" &
  pid=$!
  for _ in $(seq 60); do
    # Spring opens the port before it is ready, and health answers 503 meanwhile
    if curl -sf -o /dev/null "localhost:$port/actuator/health"; then ready=1; break; fi
    kill -0 "$pid" 2>/dev/null || break
    sleep 1
  done
  if [[ -n $ready ]]; then
    expect 200 "localhost:$port/actuator/health" || status=1
    expect 404 "localhost:$port/this-route-does-not-exist" || status=1
  else
    echo "The application did not start or is not healthy:"
    curl -s "localhost:$port/actuator/health" || true
    status=1
  fi
  kill "$pid" 2>/dev/null || true
  wait "$pid" 2>/dev/null || true
  return $status
}
if [[ $only == in:rest && $failed -eq 0 ]]; then step start starts; fi

echo "$name ${results[*]}"
if [[ -n ${GITHUB_STEP_SUMMARY:-} ]]; then
  {
    echo "### $name"
    echo
    echo "| Step | Result |"
    echo "|------|--------|"
    for r in "${results[@]}"; do echo "| ${r%%=*} | ${r#*=} |"; done
    echo
  } >> "$GITHUB_STEP_SUMMARY"
fi
exit $failed
