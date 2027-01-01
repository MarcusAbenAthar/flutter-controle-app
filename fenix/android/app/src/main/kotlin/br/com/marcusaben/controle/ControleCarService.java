package br.com.marcusaben.controle;

import android.content.Intent;

import androidx.annotation.NonNull;
import androidx.car.app.CarAppService;
import androidx.car.app.Screen;
import androidx.car.app.Session;
import androidx.car.app.model.Action;
import androidx.car.app.model.MessageTemplate;
import androidx.car.app.model.Template;
import androidx.car.app.validation.HostValidator;

/**
 * Base Android Auto: tela simples de resumo.
 * Categoria declarada: ponto de interesse (POI) — o enquadramento final
 * depende da revisao da Play Store. Comandos de voz entram via
 * App Actions/shortcuts (ver res/xml/shortcuts.xml).
 */
public class ControleCarService extends CarAppService {
    @NonNull
    @Override
    public HostValidator createHostValidator() {
        return HostValidator.ALLOW_ALL_HOSTS_VALIDATOR;
    }

    @NonNull
    @Override
    public Session onCreateSession() {
        return new Session() {
            @NonNull
            @Override
            public Screen onCreateScreen(@NonNull Intent intent) {
                return new Screen(getCarContext()) {
                    @NonNull
                    @Override
                    public Template onGetTemplate() {
                        return new MessageTemplate.Builder(
                                "Controle Diario\n"
                                        + "Resumo do dia e lancamentos por voz em breve. "
                                        + "Use os atalhos de voz do celular para lancar valores.")
                                .setTitle("Controle")
                                .setHeaderAction(Action.APP_ICON)
                                .build();
                    }
                };
            }
        };
    }
}
