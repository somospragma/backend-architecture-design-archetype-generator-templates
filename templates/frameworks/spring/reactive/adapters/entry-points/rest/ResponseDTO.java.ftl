<#-- With routes the records are in the handler, one per type -->
<#if !routes??>
package ${packageName};

import com.fasterxml.jackson.annotation.JsonProperty;

/**
 * Response DTO for ${controllerName}.
 */
public record ${controllerName}ResponseDTO(
    @JsonProperty("id")
    String id,

    @JsonProperty("name")
    String name,

    @JsonProperty("createdAt")
    String createdAt

    // TODO: Add more fields as needed
) {
}
</#if>
