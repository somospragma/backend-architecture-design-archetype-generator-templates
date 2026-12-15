package ${basePackage}.architecture;

import com.tngtech.archunit.core.domain.JavaClasses;
import com.tngtech.archunit.core.importer.ClassFileImporter;
import com.tngtech.archunit.core.importer.ImportOption;
import com.tngtech.archunit.lang.ArchRule;
import org.junit.jupiter.api.BeforeAll;
import org.junit.jupiter.api.Test;

import static com.tngtech.archunit.base.DescribedPredicate.alwaysTrue;
import static com.tngtech.archunit.core.domain.JavaClass.Predicates.resideInAPackage;
import static com.tngtech.archunit.lang.syntax.ArchRuleDefinition.classes;
import static com.tngtech.archunit.lang.syntax.ArchRuleDefinition.methods;
import static com.tngtech.archunit.library.dependencies.SlicesRuleDefinition.slices;

/**
 * Domain-Driven Design rules. The domain is organised as
 * ${basePackage}.domain.model.<context>.<aggregate>, with the shared kernel
 * (AggregateRoot, DomainEvent, DomainException) in ${basePackage}.domain.model.shared.
 *
 * - Bounded contexts do not depend on each other: they talk through ports or
 *   domain events.
 * - Aggregates do not depend on each other: they refer to other aggregates by id.
 * - Aggregates change through behaviour, never through public setters.
 * - Value objects and domain events are immutable.
 *
 * Classes directly in ${basePackage}.domain.model (entities generated before
 * plugin 1.2.0) are outside these rules.
 *
 * DO NOT MODIFY OR DELETE THIS FILE.
 * validateStructure regenerates it from the templates.
 */
class DddRulesTest {

    private static final String MODEL = "${basePackage}.domain.model";
    private static final String SHARED = MODEL + ".shared..";
    private static final String AGGREGATES = MODEL + ".*.*..";

    private static JavaClasses classes;

    @BeforeAll
    static void setup() {
        classes = new ClassFileImporter()
            .withImportOption(ImportOption.Predefined.DO_NOT_INCLUDE_TESTS)
            .importPackages("${basePackage}");
    }

    @Test
    void boundedContextsDoNotDependOnEachOther() {
        ArchRule rule = slices()
            .matching(MODEL + ".(*)..")
            .should().notDependOnEachOther()
            .ignoreDependency(alwaysTrue(), resideInAPackage(SHARED))
            .allowEmptyShould(true)
            .because("Bounded contexts talk through ports or domain events, never through each other's classes");

        rule.check(classes);
    }

    @Test
    void aggregatesDoNotDependOnEachOther() {
        ArchRule rule = slices()
            .matching(MODEL + ".(*).(*)..")
            .should().notDependOnEachOther()
            .allowEmptyShould(true)
            .because("An aggregate refers to another one by its id, never by its class");

        rule.check(classes);
    }

    @Test
    void aggregatesHaveNoPublicSetters() {
        ArchRule rule = methods()
            .that().areDeclaredInClassesThat().resideInAPackage(AGGREGATES)
            .and().haveNameMatching("set[A-Z].*")
            .should().notBePublic()
            .allowEmptyShould(true)
            .because("An aggregate changes through methods that apply business rules, not through setters");

        rule.check(classes);
    }

    @Test
    void valueObjectsAndEventsAreImmutable() {
        ArchRule rule = classes()
            .that().resideInAPackage(AGGREGATES)
            .and().areNotAssignableTo(MODEL + ".shared.AggregateRoot")
            .and().areNotAssignableTo(RuntimeException.class)
            .and().areNotInterfaces()
            .and().areNotEnums()
            .should().haveOnlyFinalFields()
            .allowEmptyShould(true)
            .because("Value objects and domain events are immutable: use records");

        rule.check(classes);
    }
}
