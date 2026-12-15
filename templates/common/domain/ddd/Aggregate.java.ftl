package ${packageName};

import ${sharedPackage}.AggregateRoot;
import ${sharedPackage}.DomainException;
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
import java.util.Objects;
<#if generatesId || needsUUID>
import java.util.UUID;
</#if>

/**
 * Aggregate root ${entityName}: the only entry point to change its state.
 *
 * - Create it with {@link #create}, which raises {@link ${entityName}Created}.
 * - Add behaviour as methods that check the business rules and change the
 *   state; never add public setters.
 * - Other aggregates refer to it by its id, never by this class.
 * - The public constructor rebuilds an existing ${entityName} (persistence
 *   adapters use it); it does not raise events.
 */
public class ${entityName} extends AggregateRoot {

    private final ${idType} id;
<#list fields as field>
    private ${field.type} ${field.name};
</#list>

    public ${entityName}(${idType} id<#list fields as field>, ${field.type} ${field.name}</#list>) {
        if (id == null) {
            throw new DomainException("${entityName} id is required");
        }
        this.id = id;
<#list fields as field>
        this.${field.name} = ${field.name};
</#list>
    }

    /** Creates a new ${entityName} and raises {@link ${entityName}Created}. */
    public static ${entityName} create(<#if !generatesId>${idType} id<#if fields?has_content>, </#if></#if><#list fields as field>${field.type} ${field.name}<#sep>, </#sep></#list>) {
        ${entityName} ${entityName?uncap_first} = new ${entityName}(<#if generatesId>${newIdExpression}<#else>id</#if><#list fields as field>, ${field.name}</#list>);
        ${entityName?uncap_first}.registerEvent(new ${entityName}Created(${entityName?uncap_first}.id, Instant.now()));
        return ${entityName?uncap_first};
    }

    public ${idType} getId() {
        return id;
    }
<#list fields as field>

    public ${field.type} get${field.name?cap_first}() {
        return ${field.name};
    }
</#list>

    @Override
    public boolean equals(Object other) {
        return this == other || other instanceof ${entityName} that && id.equals(that.id);
    }

    @Override
    public int hashCode() {
        return Objects.hash(id);
    }
}
