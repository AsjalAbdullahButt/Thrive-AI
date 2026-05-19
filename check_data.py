import pandas as pd
import numpy as np

df = pd.read_csv('data/raw/wesad_raw/WESAD.csv')

print(f'Dataset shape: {df.shape}')
print(f'\nColumns: {list(df.columns)}')
print(f'\nLabel distribution:\n{df["label"].value_counts().sort_index()}')
print(f'\nMissing values:\n{df.isnull().sum()}')
print(f'\nNumber of subjects: {df["subject"].nunique()}')
print(f'Subjects: {sorted(df["subject"].unique())}')
print(f'\nData types:\n{df.dtypes}')
print(f'\nBasic statistics:')
print(df.describe())
