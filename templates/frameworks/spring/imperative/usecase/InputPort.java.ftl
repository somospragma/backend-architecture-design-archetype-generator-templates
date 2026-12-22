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
import java.util.List;
import java.util.Optional;

/**
 * Input port for ${useCaseName}.
 * Defines the contract for this use case.
 */
public interface I${useCaseName}UseCase {

  /**
   * Executes the main use case logic.
   */
  Object execute(Object input);

  /**
   * Finds an entity by ID.
   */
  Optional<Object> findById(String id);

  /**
   * Finds all entities.
   */
  List<Object> findAll();

  /**
   * Updates an entity.
   */
  Object update(String id, Object input);

  /**
   * Deletes an entity by ID.
   */
  void delete(String id);
}
</#if>
