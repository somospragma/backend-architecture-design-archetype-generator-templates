<#-- With routes the records are in the handler, one per type -->
<#if !routes??>
package ${packageName};

import com.fasterxml.jackson.annotation.JsonProperty;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;

/**
 * Request DTO for ${controllerName}.
 */
public record ${controllerName}RequestDTO(
    @JsonProperty("id")
    @NotBlank(message = "ID is required")
    String id,

    @JsonProperty("name")
    @NotBlank(message = "Name is required")
    String name

    // TODO: Add more fields as needed
) {
}
</#if>
