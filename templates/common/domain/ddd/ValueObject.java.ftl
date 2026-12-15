package ${packageName};

import ${sharedPackage}.DomainException;
<#if needsBigDecimal>
import java.math.BigDecimal;
</#if>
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
 * Value object ${valueObjectName}: immutable, compared by its values and valid
 * from the moment it exists. Put its rules in the constructor.
 */
public record ${valueObjectName}(<#list fields as field>${field.type} ${field.name}<#sep>, </#sep></#list>) {

    public ${valueObjectName} {
<#list fields as field>
<#if !(field.primitive!false)>
        if (${field.name} == null) {
            throw new DomainException("${valueObjectName}.${field.name} is required");
        }
</#if>
</#list>
    }
}
