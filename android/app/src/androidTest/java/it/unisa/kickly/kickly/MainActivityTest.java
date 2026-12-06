package it.unisa.kickly.kickly;

import androidx.test.platform.app.InstrumentationRegistry;
import org.junit.Test;
import org.junit.runner.RunWith;
import org.junit.runners.Parameterized;
import org.junit.runners.Parameterized.Parameters;
import pl.leancode.patrol.PatrolJUnitRunner;

// Ponte tra JUnit e i test Patrol scritti in Dart (KCK-309): Android vede ogni
// patrolTest come un caso parametrizzato di questa classe. Codice preso dalla
// documentazione di Patrol 4.x (sezione "Android setup"), richiesto dal runner.
@RunWith(Parameterized.class)
public class MainActivityTest {
    // Avvia MainActivity, aspetta che l'app Dart sia pronta e chiede l'elenco
    // dei test Dart da eseguire.
    @Parameters(name = "{0}")
    public static Object[] testCases() {
        PatrolJUnitRunner instrumentation = (PatrolJUnitRunner) InstrumentationRegistry.getInstrumentation();
        instrumentation.setUp(MainActivity.class);
        instrumentation.waitForPatrolAppService();
        return instrumentation.listDartTests();
    }

    public MainActivityTest(String dartTestName) {
        this.dartTestName = dartTestName;
    }

    private final String dartTestName;

    // Esegue un singolo test Dart e ne riporta l'esito a JUnit.
    @Test
    public void runDartTest() {
        PatrolJUnitRunner instrumentation = (PatrolJUnitRunner) InstrumentationRegistry.getInstrumentation();
        instrumentation.runDartTest(dartTestName);
    }
}
