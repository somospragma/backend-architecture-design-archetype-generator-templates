package ${packageName};

<#if operations??>
<#list operationImports as import>
import ${import};
</#list>
<#if operationImports?has_content>

</#if>
/**
 * Input port for ${useCaseName}.
 * Defines the contract for this use case.
 */
public interface I${useCaseName}UseCase {
<#list operations as operation>

  ${operation.signature};
</#list>
}
<#else>
<#-- Plugins before 1.4.0 do not send the operations -->
import reactor.core.publisher.Flux;
import reactor.core.publisher.Mono;

/**
 * Input port for ${useCaseName}.
 * Defines the contract for this use case.
 */
public interface I${useCaseName}UseCase {

  /**
   * Executes the main use case logic.
   */
  Mono<Object> execute(Object input);

  /**
   * Finds an entity by ID.
   */
  Mono<Object> findById(String id);

  /**
   * Finds all entities.
   */
  Flux<Object> findAll();

  /**
   * Updates an entity.
   */
  Mono<Object> update(String id, Object input);

  /**
   * Deletes an entity by ID.
   */
  Mono<Void> delete(String id);
}
</#if>
