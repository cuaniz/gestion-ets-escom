/// La página oficial escribe los nombres de los coordinadores en mayúsculas,
/// pero deja en minúscula las letras con acento y la ñ (`RAMíREZ`,
/// `MAGAñA`): su servidor solo convierte las letras sin acento. Esta función
/// pasa a mayúsculas cada palabra que ya está en mayúsculas salvo esas
/// letras (`RAMíREZ` → `RAMÍREZ`). Una palabra escrita normal (`Ramírez`,
/// `de`) no cambia porque tiene minúsculas sin acento.
///
/// El scraper ya guarda los nombres corregidos (misma función en
/// `scraper_ets/lib/src/normalizadores.dart`); aquí se repite para los
/// periodos que se guardaron antes de la corrección.
String corregirMayusculas(String texto) {
  return texto.replaceAllMapped(RegExp(r'\S+'), (Match m) {
    final String palabra = m[0]!;
    if (RegExp('[a-z]').hasMatch(palabra)) {
      return palabra;
    }
    // Se piden al menos dos mayúsculas para no tocar palabras cortas
    // como `Né`, donde no se puede saber si iba todo en mayúsculas.
    final int mayusculas = palabra
        .split('')
        .where((String letra) => letra != letra.toLowerCase())
        .length;
    return mayusculas >= 2 ? palabra.toUpperCase() : palabra;
  });
}
