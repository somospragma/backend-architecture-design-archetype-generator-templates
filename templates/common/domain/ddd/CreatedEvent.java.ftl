package ${packageName};

import ${sharedPackage}.DomainEvent;
import java.time.Instant;
<#if idType == "UUID">
import java.util.UUID;
</#if>

/** A new ${entityName} was created. */
public record ${entityName}Created(${idType} ${entityName?uncap_first}Id, Instant occurredOn) implements DomainEvent {
}
