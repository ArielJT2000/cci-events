# App web (Firebase Hosting)

La app Flutter se publica en la raíz de Hosting. La política de privacidad sigue en `/privacidad`.

- App: https://cci-event.web.app
- Privacidad: https://cci-event.web.app/privacidad

## Publicar

```bash
./scripts/deploy_web.sh
```

O manualmente:

```bash
flutter build web --release
rm -rf build/web/privacidad
cp -R hosting/privacidad build/web/privacidad
firebase deploy --only hosting --project cci-event
```

`firebase.json` apunta `public` a `build/web`. No edites solo `hosting/` y deploys sin rebuild: la app vive en el build de Flutter.
