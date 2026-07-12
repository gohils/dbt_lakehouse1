import re


def clean_markdown_file(input_file, output_file):
    with open(input_file, "r", encoding="utf-8") as f:
        content = f.read()

    lines = content.splitlines()

    cleaned = []
    inside_code_block = False
    previous_blank = False

    for line in lines:

        # Detect markdown code blocks
        if line.strip().startswith("```"):
            inside_code_block = not inside_code_block

        # Remove trailing spaces
        line = line.rstrip()

        # Remove excessive blank lines
        if line.strip() == "":
            if previous_blank:
                continue
            previous_blank = True
            cleaned.append("")
        else:
            previous_blank = False

            # Outside code blocks normalize headings/list spacing
            if not inside_code_block:
                line = re.sub(r"[ \t]+$", "", line)

            cleaned.append(line)


    text = "\n".join(cleaned)


    # Remove extra blank line before and after code blocks
    text = re.sub(
        r"\n{3,}",
        "\n\n",
        text
    )


    # SQL cleanup inside code blocks
    def clean_sql(match):

        sql = match.group(1)

        # Remove empty lines
        sql = re.sub(
            r"\n\s*\n+",
            "\n",
            sql
        )

        # Remove spaces after commas
        sql = re.sub(
            r",\s*\n",
            ",\n",
            sql
        )

        # Normalize multiple spaces
        sql = re.sub(
            r"[ ]{2,}",
            " ",
            sql
        )

        return "```\n" + sql.strip() + "\n```"


    # Apply only to SQL blocks
    text = re.sub(
        r"```sql(.*?)```",
        lambda m: clean_sql(m),
        text,
        flags=re.DOTALL
    )


    with open(output_file, "w", encoding="utf-8") as f:
        f.write(text)


# Usage
clean_markdown_file(
    "dbt_lakehouse_guide.md",
    "dbt_lakehouse_guide_clean.md"
)

print("Completed")