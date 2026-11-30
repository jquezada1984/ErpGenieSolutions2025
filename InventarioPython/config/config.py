import os
from dotenv import load_dotenv

load_dotenv()


def _forzar_psycopg2(url: str) -> str:
    """SQLAlchemy 2.1 usa psycopg 3 con postgresql://. Las imagenes traen psycopg2."""
    value = (url or '').strip()
    if '://' not in value:
        return value
    scheme, rest = value.split('://', 1)
    if scheme.lower() in ('postgres', 'postgresql', 'postgresql+psycopg'):
        return 'postgresql+psycopg2://' + rest
    return value


class Config:
    SQLALCHEMY_DATABASE_URI = _forzar_psycopg2(os.getenv(
        'DATABASE_URL',
        'postgresql://postgres:postgres@localhost:5432/postgres'
    ))
    SQLALCHEMY_TRACK_MODIFICATIONS = False
    SECRET_KEY = os.getenv('SECRET_KEY', 'supersecret')
    CORS_ORIGINS = os.getenv('CORS_ORIGINS', '*').split(',')
