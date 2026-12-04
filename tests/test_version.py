"""Teste de versao TechSolutions.

Verifica se o marcador de versao em app/index.html corresponde
ao conteudo do arquivo VERSION.
Deve FALHAR se houver divergencia (teste negativo da Etapa B).
Uso: python3 -m unittest discover -s tests -v
"""
import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent


class TestVersion(unittest.TestCase):
    def test_marcador_corresponde_a_version(self):
        version = (ROOT / "VERSION").read_text(encoding="utf-8").strip()
        self.assertRegex(
            version, r"^\d+\.\d+\.\d+$",
            f"VERSION invalido: {version!r} (esperado ex.: 2.0.0)",
        )
        html = (ROOT / "app" / "index.html").read_text(encoding="utf-8")

        # Marcador visivel: "Versao 2.0.0" e atributo data-version="2.0.0"
        self.assertIn(
            f"Versão {version}", html,
            f"app/index.html nao contem o marcador 'Versão {version}'",
        )
        self.assertIn(
            f'data-version="{version}"', html,
            f"app/index.html nao contem data-version=\"{version}\"",
        )
        # Comentario de versao tambem deve bater, se existir
        comentarios = re.findall(r"<!--\s*VERSION:\s*([0-9.]+)\s*-->", html)
        for comentario in comentarios:
            self.assertEqual(
                comentario, version,
                f"Comentario VERSION:{comentario} diverge de VERSION ({version})",
            )


if __name__ == "__main__":
    unittest.main()
