package ${packageName};

import ${sharedPackage}.DomainEvent;
<#if needsBigDecimal>
import java.math.BigDecimal;
</#if>
import java.time.Instant;
<#if needsLocalDate>
import java.time.LocalDate;
</#if>
<#if needsLocalDateTime>
import java.time.LocalDateTime;
</#if>
<#if needsUUID>
import java.util.UUID;
</#if>

/**
 * Domain event ${eventName}<#if aggregateName?has_content> raised by ${aggregateName}</#if>.
 * Name it in past tense and keep only the data consumers need.
 */
public record ${eventName}(<#list fields as field>${field.type} ${field.name}, </#list>Instant occurredOn) implements DomainEvent {
}
