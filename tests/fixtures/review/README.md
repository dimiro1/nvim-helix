These are synthetic responses shaped from GitHub's published schemas, not
captured live responses. The PR numbers deliberately differ from stack order,
and entries arrive out of order across two pages. The integration helper
generates PR responses with commits from its real temporary Git repository. Worktrunk also runs normally to create and
remove the review worktrees.

- https://docs.github.com/en/rest/pulls/stacks#get-a-pull-request-stack
- https://docs.github.com/en/graphql/reference/pulls#pullrequeststackentry

The fake `gh` executable validates the endpoint, hostname, API version, query
fields, stack node ID, and pagination cursor before returning a response. It
never contacts GitHub. The optional live test uses the real executable instead.

Run the optional check with an existing stack and its known open PR order:

```sh
NVIM_REVIEW_TEST_REPO=owner/repo NVIM_REVIEW_TEST_STACK=42 \
  NVIM_REVIEW_TEST_PRS=125,141,112 make test-review-live
```

This clones into a temporary directory, exercises the public review commands,
and removes its local files afterward. It does not create or modify GitHub
resources. It is not run by `make test`.
