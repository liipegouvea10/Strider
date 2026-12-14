abstract class MotorVoz {
  Future<bool> preparar();
  Future<void> falar(String texto);
  Future<void> parar();
}
