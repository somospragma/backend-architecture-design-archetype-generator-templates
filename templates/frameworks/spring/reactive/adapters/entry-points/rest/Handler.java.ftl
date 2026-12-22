package ${packageName};

<#if routes??>
<#assign parsesParameters = false>
<#list routes as route><#list route.pathParameters + route.queryParameters as p><#if p.type != "String"><#assign parsesParameters = true></#if></#list></#list>
<#if useCaseName?? && useCaseName?has_content>
import ${useCaseImport};
</#if>
import lombok.RequiredArgsConstructor;
<#if routes?filter(r -> (r.bodyType!"")?contains("<"))?has_content>
import org.springframework.core.ParameterizedTypeReference;
</#if>
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Component;
import org.springframework.web.reactive.function.server.ServerRequest;
import org.springframework.web.reactive.function.server.ServerResponse;
<#if parsesParameters>
import org.springframework.web.server.ResponseStatusException;
</#if>
import reactor.core.publisher.Mono;

<#if parsesParameters>
import java.time.DateTimeException;
import java.util.function.Function;
</#if>
<#list routeImports as import>
import ${import};
</#list>

/**
 * Handler for ${controllerName} REST endpoints.
 * ${controllerName}Router sends each route to its method. Endpoints answer
 * 501 Not Implemented until you complete them.
 */
@Component
@RequiredArgsConstructor
public class ${controllerName}Handler {
<#if useCaseName?? && useCaseName?has_content>

    private final ${useCaseType} ${useCaseName?uncap_first}UseCase;
</#if>
<#-- Text to type: the parser of each type a path or query parameter can have -->
<#function parser type>
  <#if type == "UUID"><#return "UUID::fromString"></#if>
  <#if ["BigDecimal", "BigInteger"]?seq_contains(type)><#return type + "::new"></#if>
  <#if ["Integer", "Long", "Double", "Boolean", "Short", "Float", "Byte"]?seq_contains(type)><#return type + "::valueOf"></#if>
  <#return type + "::parse">
</#function>
<#list routes as route>

    /** ${route.method} ${route.path}: answers <#if route.responseType == "Void">no body<#else>${route.responseType?replace("<", " of ")?replace(">", "")}</#if>. */
    public Mono<ServerResponse> ${route.name}(ServerRequest request) {
<#list route.pathParameters as p>
<#if p.type == "String">
        String ${p.variable} = request.pathVariable("${p.name}");
<#else>
        ${p.type} ${p.variable} = parse("${p.name}", request.pathVariable("${p.name}"), ${parser(p.type)});
</#if>
</#list>
<#list route.queryParameters as p>
<#if p.type == "String">
        String ${p.variable} = request.queryParam("${p.name}").orElse(null);
<#else>
        ${p.type} ${p.variable} = request.queryParam("${p.name}")
            .map(value -> parse("${p.name}", value, ${parser(p.type)})).orElse(null);
</#if>
</#list>
        // TODO: Map the request<#if useCaseName?? && useCaseName?has_content>, call ${useCaseName?uncap_first}UseCase.${route.useCaseMethod}(...)</#if> and answer ${route.status}
<#if route.bodyType??>
        return request.bodyToMono(<#if route.bodyType?contains("<")>new ParameterizedTypeReference<${route.bodyType}>() {}<#else>${route.bodyType}.class</#if>)
            .flatMap(body -> ServerResponse.status(HttpStatus.NOT_IMPLEMENTED).build())
            .switchIfEmpty(ServerResponse.badRequest().build());
<#else>
        return ServerResponse.status(HttpStatus.NOT_IMPLEMENTED).build();
</#if>
    }
</#list>
<#if parsesParameters>

    /** Reads a parameter; a value with the wrong format is the client's mistake (400). */
    private static <T> T parse(String name, String value, Function<String, T> parser) {
        try {
            return parser.apply(value);
        } catch (IllegalArgumentException | DateTimeException e) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Invalid value for " + name, e);
        }
    }
</#if>
<#list requestRecords as record>

    /** Body of a request. */
    public record ${record}(
        // TODO: Add the fields clients send
    ) {}
</#list>
<#list responseRecords as record>

    /** Body of a response. */
    public record ${record}(
        // TODO: Add the fields clients receive
    ) {}
</#list>
}
<#else>
<#-- Plugins before 1.4.0 do not send the routes -->
import lombok.RequiredArgsConstructor;
import org.springframework.http.HttpStatus;
import org.springframework.http.MediaType;
import org.springframework.stereotype.Component;
import org.springframework.web.reactive.function.server.ServerRequest;
import org.springframework.web.reactive.function.server.ServerResponse;
import reactor.core.publisher.Mono;

/**
 * Handler for ${controllerName} REST endpoints.
 * Contains request handling methods that accept ServerRequest and return Mono<ServerResponse>.
 *
 * Note: This class uses @Component instead of @RestController,
 * following the functional endpoint model for Spring WebFlux.
 */
@Component
@RequiredArgsConstructor
public class ${controllerName}Handler {

    // TODO: Inject use case port
    // private final I${controllerName}UseCase ${controllerName?uncap_first}UseCase;

    public Mono<ServerResponse> getAll(ServerRequest request) {
        // TODO: Implement get all logic using use case
        return ServerResponse.ok()
            .contentType(MediaType.APPLICATION_JSON)
            .bodyValue("[]");
    }

    public Mono<ServerResponse> getById(ServerRequest request) {
        String id = request.pathVariable("id");
        // TODO: Implement get by id logic using use case
        return ServerResponse.ok()
            .contentType(MediaType.APPLICATION_JSON)
            .bodyValue("{}");
    }

    public Mono<ServerResponse> create(ServerRequest request) {
        // TODO: Implement create logic using use case
        return request.bodyToMono(Object.class)
            .flatMap(body -> ServerResponse.status(HttpStatus.CREATED)
                .contentType(MediaType.APPLICATION_JSON)
                .bodyValue(body));
    }

    public Mono<ServerResponse> update(ServerRequest request) {
        String id = request.pathVariable("id");
        // TODO: Implement update logic using use case
        return request.bodyToMono(Object.class)
            .flatMap(body -> ServerResponse.ok()
                .contentType(MediaType.APPLICATION_JSON)
                .bodyValue(body));
    }

    public Mono<ServerResponse> delete(ServerRequest request) {
        String id = request.pathVariable("id");
        // TODO: Implement delete logic using use case
        return ServerResponse.noContent().build();
    }
}
</#if>
