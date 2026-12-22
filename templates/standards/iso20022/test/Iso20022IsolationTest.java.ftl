package ${packageName};

import com.tngtech.archunit.core.importer.ClassFileImporter;
import com.tngtech.archunit.core.importer.ImportOption;
import org.junit.jupiter.api.Test;

import static com.tngtech.archunit.lang.syntax.ArchRuleDefinition.noClasses;

/**
 * ISO 20022 messages stay in their anti-corruption layer: the rest of the
 * project works with the domain's value objects.
 */
class Iso20022IsolationTest {

    @Test
    void onlyTheAntiCorruptionLayerKnowsTheMessages() {
        noClasses()
            .that().resideOutsideOfPackage("${infrastructurePackage}.iso20022..")
            .should().dependOnClassesThat().resideInAPackage("com.prowidesoftware..")
            .because("Changing the message library or version must only touch the mappers")
            .check(new ClassFileImporter()
                .withImportOption(ImportOption.Predefined.DO_NOT_INCLUDE_TESTS)
                .importPackages("${basePackage}"));
    }
}
