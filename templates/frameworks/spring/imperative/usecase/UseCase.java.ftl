package ${implPackage};

<#if operations??>
<#if inputPort!true>
import ${packageName}.I${useCaseName}UseCase;
</#if>
<#list operationImports as import>
import ${import};
</#list>
import lombok.RequiredArgsConstructor;

/**
 * Use case implementation for ${useCaseName}.
 * Contains the business logic for this use case.
 *
 * Note: This class is automatically registered as a Spring bean
 * through component scanning configured in UseCasesConfig.
 */
@RequiredArgsConstructor
public class ${useCaseName}UseCase<#if inputPort!true> implements I${useCaseName}UseCase</#if> {

  // TODO: Inject the output ports this use case needs, for example:
  // private final IOrderGateway gateway;
<#list operations as operation>

<#if inputPort!true>
  @Override
</#if>
  public ${operation.signature} {
    // TODO: Implement business logic
    throw new UnsupportedOperationException("${useCaseName}UseCase.${operation.name} is not implemented yet");
  }
</#list>
}
<#else>
<#-- Plugins before 1.4.0 do not send the operations -->
<#if inputPort!true>
import ${packageName}.I${useCaseName}UseCase;
</#if>

import java.util.List;
import java.util.Optional;

import lombok.RequiredArgsConstructor;

/**
 * Use case implementation for ${useCaseName}.
 * Contains the business logic for this use case.
 *
 * Note: This class is automatically registered as a Spring bean
 * through component scanning configured in UseCasesConfig.
 */
@RequiredArgsConstructor
public class ${useCaseName}UseCase<#if inputPort!true> implements I${useCaseName}UseCase</#if> {

  // TODO: Inject required ports (gateways, services, etc.)
  // Example:
  // private final I${r"${entityName}"}Gateway gateway;

  /**
   * Executes the main use case logic.
   */
<#if inputPort!true>
  @Override
</#if>
  public Object execute(Object input) {
    // TODO: Implement business logic
    return input;
  }

  /**
   * Finds an entity by ID.
   */
<#if inputPort!true>
  @Override
</#if>
  public Optional<Object> findById(String id) {
    // TODO: Implement find by id logic
    return Optional.empty();
  }

  /**
   * Finds all entities.
   */
<#if inputPort!true>
  @Override
</#if>
  public List<Object> findAll() {
    // TODO: Implement find all logic
    return List.of();
  }

  /**
   * Updates an entity.
   */
<#if inputPort!true>
  @Override
</#if>
  public Object update(String id, Object input) {
    // TODO: Implement update logic
    return input;
  }

  /**
   * Deletes an entity by ID.
   */
<#if inputPort!true>
  @Override
</#if>
  public void delete(String id) {
    // TODO: Implement delete logic
  }
}
</#if>
